"""Run pinned SDK405 smoke and workflow tests from a local verified archive."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser()
for name in ('archive', 'work', 'smoke-script', 'workflow-script'):
    parser.add_argument('--' + name, type=Path, required=True)
parser.add_argument('--sha256', required=True)
args = parser.parse_args()
assert not args.work.exists() and args.work.resolve() != Path('/')
with args.archive.open('rb') as stream:
    assert hashlib.file_digest(stream, 'sha256').hexdigest() == args.sha256
args.work.mkdir(mode=0o700)
reports = []
for name, script, parameters, markers in [
    ('smoke', args.smoke_script, [str(args.work / 'smoke'), str(args.archive)],
        ['GENERATORS_OK', 'FSHARP_CONSOLE_OK', 'RAZOR_HTTP_OK', 'HTTP_SYS_BEHAVIOR_OK', 'SDK405_TRIAL2_SMOKE_OK']),
    ('workflows', args.workflow_script, [str(args.work / 'smoke/dotnet'), str(args.work / 'workflows')],
        ['LOCAL_PACKAGE_PUBLISH_APPHOST_OK', 'LOCAL_DOTNET_TOOL_SHIM_OK', 'SDK405_TRIAL2_WORKFLOWS_OK']),
]:
    path = args.work / (name + '.log')
    with path.open('xb') as log:
        subprocess.run(['/bin/bash', str(script), *parameters], stdout=log, stderr=subprocess.STDOUT, check=True)
    data = path.read_bytes()
    assert all(marker.encode() in data for marker in markers)
    reports.append({'test': name, 'status': 'passed', 'log': path.name,
        'sha256': hashlib.sha256(data).hexdigest(), 'scriptSha256': hashlib.sha256(script.read_bytes()).hexdigest()})
    print('ACTUAL_RISCV_TEST_PASSED', name, flush=True)
report = {'status': 'ACTUAL_SDK405_RISCV_SMOKE_AND_WORKFLOWS_PASSED',
    'sdkSha256': args.sha256, 'sdkVersion': '10.0.405', 'reports': reports,
    'environment': 'Debian 13 RISC-V64 QEMU TCG; fresh CLI/NuGet homes; local-only package feeds',
    'completedAtUtc': datetime.now(timezone.utc).isoformat(),
    'scope': 'Recorded emulator SDK smoke/workflows only; reference API and archive version acceptance are separate'}
(args.work / 'results.json').write_text(json.dumps(report, indent=2) + '\n')
print('SDK405_TRIAL2_RISCV_ACCEPTANCE_OK', json.dumps(report), flush=True)
