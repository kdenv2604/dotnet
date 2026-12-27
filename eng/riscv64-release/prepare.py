"""Prepare fresh source-build inputs without historical paths or inherited caches."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile


def fail(message):
    raise SystemExit(message)


def digest(path, algorithm="sha256"):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def verify(path, record):
    for algorithm in ("sha256", "sha512"):
        if algorithm in record:
            if digest(path, algorithm) != record[algorithm]:
                fail("Input digest mismatch: " + str(path))
            return
    fail("Input has no pinned digest: " + str(path))


def extract(archive, destination, source=False):
    destination.mkdir()
    command = ["tar", "--extract", "--gzip", "--file", str(archive),
               "--directory", str(destination), "--no-same-owner",
               "--no-same-permissions", "--keep-old-files"]
    if source:
        command.append("--strip-components=1")
    subprocess.run(command, check=True)


def verify_sdk_members(archive, destination):
    regular = set()
    with tarfile.open(archive, "r|gz") as package:
        for member in package:
            name = member.name.removeprefix("./")
            target = destination / name
            if member.isfile():
                if target.is_symlink() or not target.is_file() or name in regular:
                    fail("Invalid extracted SDK member: " + name)
                original = hashlib.file_digest(package.extractfile(member), "sha256").hexdigest()
                if digest(target) != original:
                    fail("Extracted SDK member differs: " + name)
                regular.add(name)
            elif member.issym():
                if not target.is_symlink() or os.readlink(target) != member.linkname:
                    fail("Extracted SDK symlink differs: " + name)
    actual = {p.relative_to(destination).as_posix() for p in destination.rglob("*")
              if p.is_file() and not p.is_symlink()}
    if regular != actual or len(regular) < 4000:
        fail("Unexpected installed SDK file set")
    return len(regular)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kit", type=Path, required=True)
    parser.add_argument("--source-archive", type=Path, required=True)
    parser.add_argument("--sdk-archive", type=Path, required=True)
    parser.add_argument("--psb-archive", type=Path, required=True)
    parser.add_argument("--nuget-dir", type=Path, required=True)
    parser.add_argument("--shared-archive", type=Path)
    parser.add_argument("--work", type=Path, required=True)
    args = parser.parse_args()
    if os.geteuid() == 0:
        fail("Run preparation as an unprivileged user")
    kit = args.kit.resolve(strict=True)
    inputs = json.loads((kit / "INPUTS.json").read_text(encoding="utf-8"))
    provenance = json.loads((kit / "SOURCE-PROVENANCE.json").read_text(encoding="utf-8"))
    work = args.work.resolve(strict=True)
    if work == Path("/") or any(work.iterdir()):
        fail("The writable work directory must exist and be empty")
    if shutil.disk_usage(work).free < 60 * 1024**3:
        fail("Preparation requires at least 60 GiB free")
    source_archive = args.source_archive.resolve(strict=True)
    sdk_archive = args.sdk_archive.resolve(strict=True)
    psb_archive = args.psb_archive.resolve(strict=True)
    nuget_dir = args.nuget_dir.resolve(strict=True)
    for path, record in ((source_archive, inputs["sourceArchive"]),
                         (sdk_archive, inputs["officialSdk"]),
                         (psb_archive, inputs["officialPsb"])):
        verify(path, record)
    for item in inputs["additions"]:
        name = item["file"]
        if Path(name).name != name or not name.endswith(".nupkg"):
            fail("Invalid addition filename")
        verify(nuget_dir / name, item)
    shared = work / "shared"
    if "sharedPsb" in inputs:
        if args.shared_archive is None:
            fail("This SDK requires the accepted shared-components PSB archive")
        shared_archive = args.shared_archive.resolve(strict=True)
        verify(shared_archive, inputs["sharedPsb"])
    elif args.shared_archive is not None:
        fail("This SDK does not take a prebuilt shared-components PSB")

    sdk, packages, source, home = [work / name for name in ("sdk", "packages", "source", "home")]
    extract(sdk_archive, sdk)
    sdk_file_count = verify_sdk_members(sdk_archive, sdk)
    extract(psb_archive, packages)
    original = []
    for path in sorted(packages.rglob("*")):
        if path.is_dir():
            continue
        if path.is_symlink() or not path.is_file():
            fail("Unexpected original PSB entry: " + str(path))
        original.append({"file": path.relative_to(packages).as_posix(), "sha256": digest(path)})
    if len(original) != inputs["originalPsbFileCount"]:
        fail("Unexpected original PSB file count")
    existing = {p.name.casefold(): p for p in packages.glob("*.nupkg")}
    for item in inputs["additions"]:
        name = item["file"]
        if name.casefold() in existing:
            verify(existing[name.casefold()], item)
        else:
            shutil.copyfile(nuget_dir / name, packages / name)
            existing[name.casefold()] = packages / name
    if "preparedPsbFileCount" in inputs:
        if sum(p.is_file() for p in packages.rglob("*")) != inputs["preparedPsbFileCount"]:
            fail("Unexpected prepared PSB file count")
    if "sharedPsb" in inputs:
        extract(shared_archive, shared)
        names = {p.name.casefold() for p in shared.glob("*.nupkg")}
        if len(names) != inputs["sharedPsb"]["packageCount"]:
            fail("Unexpected shared-components package set")
    extract(source_archive, source, source=True)
    home.mkdir(mode=0o700)
    env = dict(PATH="/usr/bin:/bin", LC_ALL="C", HOME=str(home), TMPDIR=str(home),
               DOTNET_ROOT=str(sdk), DOTNET_CLI_HOME=str(home), NUGET_PACKAGES=str(home / "packages"),
               DotNetUseShippingVersions="true", OfficialBuildId=provenance["officialBuildId"],
               DOTNET_PROCESSOR_COUNT="1", CMAKE_BUILD_PARALLEL_LEVEL="1",
               DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_NOLOGO="1",
               DOTNET_SKIP_FIRST_TIME_EXPERIENCE="1", DOTNET_MULTILEVEL_LOOKUP="0",
               DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="true",
               DOTNET_GENERATE_ASPNET_CERTIFICATE="false", DOTNET_ADD_GLOBAL_TOOLS_TO_PATH="false",
               MSBUILDDISABLENODEREUSE="1")
    version = subprocess.check_output([str(sdk / "dotnet"), "--version"], cwd=work, env=env, text=True).strip()
    if version != inputs["bootstrapVersion"]:
        fail("Unexpected official bootstrap SDK version: " + version)
    subprocess.run(["bash", "./prep-source-build.sh", "--no-sdk", "--no-bootstrap", "--no-artifacts",
                    "--no-prebuilts", "--with-sdk", str(sdk), "--with-packages", str(packages)],
                   cwd=source, env=env, check=True)
    subprocess.run([sys.executable, str(kit / "apply-patches.py"), "--source", str(source)],
                   env=env, check=True)
    result = {"status": "PREPARED_BUILD_NOT_STARTED", "sdkVersion": inputs["sdkVersion"],
              "bootstrapVersion": version, "officialSdkRegularFilesVerified": sdk_file_count,
              "originalPsbFiles": len(original), "shippingVersions": True,
              "officialBuildId": provenance["officialBuildId"],
              "upstreamVmrRevision": provenance["upstreamVmrRevision"]}
    for name, value in (("preparation-result.json", result), ("original-psb-member-manifest.json", original),
                        ("input-provenance.json", inputs), ("source-provenance.json", provenance)):
        (work / name).write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result), flush=True)


if __name__ == "__main__":
    main()
