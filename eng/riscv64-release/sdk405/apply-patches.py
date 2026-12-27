"""Apply the exact accepted vendor patch sequence to a fresh upstream tree."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    args = parser.parse_args()
    kit = Path(__file__).resolve().parent
    source = args.source.resolve(strict=True)
    if source == Path(source.anchor) or not (source / "prep-source-build.sh").is_file():
        raise SystemExit("Expected a freshly extracted upstream VMR source tree")
    provenance = json.loads((kit / "SOURCE-PROVENANCE.json").read_text(encoding="utf-8"))
    for item in provenance["patchesInApplicationOrder"]:
        patch = kit / item["file"]
        if hashlib.sha256(patch.read_bytes()).hexdigest() != item["sha256"]:
            raise SystemExit("Patch digest mismatch: " + item["file"])
        command = ["git", "apply"]
        if item["applyDirectory"]:
            command.append("--directory=" + item["applyDirectory"])
        subprocess.run(command + ["--check", str(patch)], cwd=source, check=True)
        subprocess.run(command + [str(patch)], cwd=source, check=True)
    for name, expected in provenance["acceptedSourceSha256Lf"].items():
        data = (source / name).read_bytes().replace(b"\r\n", b"\n")
        if hashlib.sha256(data).hexdigest() != expected:
            raise SystemExit("Source differs from accepted build: " + name)
    print("EXACT_ACCEPTED_SOURCE_PATCHES_VERIFIED")


if __name__ == "__main__":
    main()
