"""Reproduce the two .NET10 HTTP.sys regression failures and two passing fixes."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import xml.etree.ElementTree as ET


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--tests", type=Path, required=True)
    parser.add_argument("--work", type=Path, required=True)
    parser.add_argument("--dotnet", default="dotnet")
    args = parser.parse_args()
    kit = Path(__file__).resolve().parent
    source_root = args.source_root.resolve(strict=True)
    source_path = args.source.resolve(strict=True)
    tests_path = args.tests.resolve(strict=True)
    work = args.work.resolve()
    if not source_path.is_relative_to(source_root) or not tests_path.is_relative_to(source_root):
        raise SystemExit("Source and test files must belong to the supplied source root")
    if work.is_relative_to(source_root):
        raise SystemExit("Regression output must be outside the source root")
    source = source_path.read_bytes().replace(b"\r\n", b"\n")
    tests = tests_path.read_bytes().replace(b"\r\n", b"\n")
    accepted = json.loads((kit / "RESULTS.json").read_text(encoding="utf-8"))
    expected_test = accepted["cases"][-1]["testSha256"]
    expected_source = "ee0fa50745f3fd8122a236783c20086b0c0fd119fbfb076527936c6821ad9662"
    if hashlib.sha256(source).hexdigest() != expected_source:
        raise SystemExit("Expected the exact checked .NET10 stub source")
    if hashlib.sha256(tests).hexdigest() != expected_test:
        raise SystemExit("Test source differs from the checked regression tests")
    unsupported = b'=> throw new PlatformNotSupportedException("HTTP.sys is unavailable in this .NET build.");'
    if source.count(unsupported) != 2:
        raise SystemExit("Expected exactly the two checked fail-fast overloads")
    if work.exists():
        raise SystemExit("Use a new output directory outside the source checkout")
    work.mkdir(parents=True, mode=0o700)
    for name in ("global.json", "NuGet.Config"):
        shutil.copyfile(kit / (name + ".template"), work / name)
    env = os.environ.copy()
    env.update(DOTNET_CLI_HOME=str(work / "cli-home"), NUGET_PACKAGES=str(work / "packages"),
               DOTNET_SKIP_FIRST_TIME_EXPERIENCE="1", DOTNET_CLI_TELEMETRY_OPTOUT="1",
               DOTNET_NOLOGO="1", DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="true",
               MSBUILDDISABLENODEREUSE="1")
    version = subprocess.check_output([args.dotnet, "--version"], cwd=work, env=env, text=True).strip()
    if version != "10.0.403":
        raise SystemExit("The recorded harness requires published stable SDK 10.0.403")
    results = []
    for name, data, passed, failed in (
        ("api-backport-before-failfast", source.replace(unsupported, b"=> hostBuilder;"), 0, 2),
        ("candidate", source, 2, 0),
    ):
        case = work / name
        case.mkdir()
        shutil.copyfile(kit / "Fixture.csproj.template", case / "Fixture.csproj")
        (case / "SourceBuildStubs.cs").write_bytes(data)
        (case / "WebHostBuilderHttpSysExtensionsTests.cs").write_bytes(tests)
        command = [args.dotnet, "test", "Fixture.csproj", "-c", "Release", "-m:1",
                   "--logger", "trx;LogFileName=results.trx", "--results-directory", "results"]
        with (case / "test.log").open("wb") as log:
            run = subprocess.run(command, cwd=case, env=env, stdout=log, stderr=subprocess.STDOUT)
        trx = case / "results/results.trx"
        if not trx.is_file():
            raise SystemExit("No actual xUnit execution; inspect " + str(case / "test.log"))
        namespace = {"t": "http://microsoft.com/schemas/VisualStudio/TeamTest/2010"}
        counts = ET.parse(trx).getroot().find("t:ResultSummary/t:Counters", namespace).attrib
        if (int(counts["total"]), int(counts["passed"]), int(counts["failed"])) != (2, passed, failed):
            raise SystemExit("Unexpected actual results: " + name + " " + json.dumps(counts))
        if (run.returncode == 0) != (failed == 0):
            raise SystemExit("Test process exit disagrees with TRX results")
        results.append({"case": name, "exitCode": run.returncode, "counters": counts,
                        "sourceSha256": hashlib.sha256(data).hexdigest()})
        print(name + ": " + str(passed) + " passed, " + str(failed) + " failed", flush=True)
    result = {"status": "NET10_BEFORE_AFTER_REGRESSION_REPLAY_PASSED", "sdk": version,
              "sourceSha256": expected_source, "testSha256": expected_test, "cases": results,
              "scope": "Standalone full-stub/xUnit execution; branch-native full repository CI is separate"}
    (work / "results.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
