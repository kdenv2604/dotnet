# SDK405 trial2: corrected exported-package version guard

Status update, 27 December 2026: the full build completed in **00:22:44.53**,
zero warnings and zero errors. Full archive version/native checks and actual
reference-API acceptance passed. Actual RISC-V emulator smoke and workflow execution also passed.
Release publication remains pending.
Use the immutable source/bootstrap/shared inputs and the two source patches
documented in SDK405-RELEASE-TRIAL1-REPRO-EN-20261227.md. Versions, package
contents, source fixes and pinned shipping/build identity are unchanged.

## Trial1 stopped; its successful F# build was not an SDK completion

The first guard assumed that the exported F# Shipping directory contained a
FSharp.Core nupkg. SDK405 builds FSharp.Core in its internal Dependency/Shipping
directory but exports Microsoft.FSharp.Compiler. The guard saw zero matching
Core packages and stopped its own build at 00:29 UTC while Roslyn was running.
Roslyn exited143 due to that stop; its log contains no independent compiler
error. No OOM event was found. The stopped build is not accepted or promoted.

The actual exported Microsoft.FSharp.Compiler package was independently read
by the version checker: **204 managed images, zero forbidden versions and zero
read errors**. F# itself had completed successfully at 00:28:10 UTC. No product
binary was replaced, repacked or edited to satisfy the check.

## Guard correction and controls

The new guard checks **all nupkg exports in each completed component's real
Shipping directory**, for F# and Roslyn. It requires at least one package,
propagates any nonzero checker exit and requires a positive managed-image count
with zero findings/read errors. The full final SDK/PSB gate remains mandatory.
This avoids guessing an internal dependency-package filename that is not an
exported product of that component.

The exact new function passed three controls before launch:

- An empty export directory is rejected.
- The actual exported F# package passes, with 204 managed images checked.
- An isolated checker test double returning17 is rejected even when the shell
  function is called from a conditional.

The test double lives only in a dedicated guard-control directory. It is not
an input, resolver, bootstrap or file under any actual SDK/build directory.
The real bootstrap is freshly extracted from the pinned official SDK404 and
all installed regular files are verified again. Source/input validation and
runtime signature checks are not weakened.

## Fresh retry

`prepare-sdk405-trial2-launch-20261227.py` generates the reviewed retry from the
saved templates and tested guard. `start-sdk405-trial2-fresh-chain-20261227.py`
stages the exact scripts and starts fresh preparation, an orchestrator waiting
for preparation success and a postbuild checker waiting for an actual launch.
No stopped restored-cache/source state is reused. The read-only input ISO and
accepted sysroot/JIT have the same pinned hashes as trial1.

New work: `/var/tmp/sdk405-release-trial2-20261227`.
New private read-only sysroot mount: `/run/sdk405-build-sysroot2-ro`.
Units: `blockpost-sdk405-release-trial2-{prep,orchestrator,build,guard,postbuild}-20261227.service`.
The build wrapper still uses one worker, clean environment, shipping versions
and OfficialBuildId20261227.1 in the environment and explicit properties.
The build driver now handles TERM/INT through its cleanup path so an aborted
build can unmount its private bind mount. The postbuild checker waits for the
new launch-result.json before examining a build unit that does not yet exist.

The old failed source/logs remain preserved as evidence; generated trial1
artifacts are not relabeled as trial2. Follow the same complete SDK/PSB
version/native/API and actual Debian13 RISC-V execution acceptance. Require
SDK405_RELEASE_TRIAL2_BUILD_OK and guard/postbuild success; an orchestrator
exit, absent transient unit or successful F# stage is not overall completion.

## Completed archive and API checks

Early exports passed: F# 204 and Roslyn 634 managed images, zero forbidden
versions and zero read errors. Full actual SDK405 scan: **2806 images**;
actual PSB405: **4475 images**; zero findings/read errors. Their pre/post
SHA-256 digests match. The four native runtime/host members are unchanged
accepted SDK116 runtime bytes and retain ELF64 RISC-V identities.

SDK archive SHA-256:
`711d2abd733b4d3b886c1d074cf5308a7db045ad99def7dce949c488c01b1588`.
PSB archive SHA-256:
`9badc7eeaf141fa797d8f0e0da5f1fa33c4ace4b0e7478a75519b9bfdeb542be`.
The two symbol archives and full evidence tar were saved alongside them in
`J:/Linux_Risk5/sdk-10.0.405-release-trial2-20261227`, after both guest and host
digest verification through a dedicated cold exchange disk.

Actual reference packs were extracted from that pinned SDK archive. All 167
core binding identities/forwarding maps passed; the 107 declaration assemblies
passed strict forward/reverse API and decoded nullability. All 140 ASP.NET
reference assemblies passed the same strict/nullable gate. Validator hashes
match the previously accepted SDK116 tool/evidence bundle; controls were not
rerun without a changed tool. No diagnostic DLL was substituted. Complete
reports: sdk405-trial2-reference-api-20261227/results.json and subdirectories.

The original postbuild packaging step failed after the successful checks:
the new launcher named its manifest staged-script-manifest.json, but the
packager still requested launcher-script-manifest.json. The original failed
log/partial tar remain preserved. The real generator/postbuild sources now
use the actual staged manifest name. A separate r2 packager required the
successful existing version/native reports and unchanged product digests,
then preserved all actual scripts/manifests/build logs in a verified tar.
Successful version scans were not unnecessarily repeated. R2 evidence SHA-256
`afb02c6a7fc8b34731c46433caaeaf90970f587c4670e7312c116ef35f6ff64c`.

## Portable emulator replay

Use the local archive after verifying its expected digest. The portable
sdk405-riscv-acceptance-driver-20261227.py accepts --archive, --sha256, --work,
--smoke-script and --workflow-script. The supplied shell scripts take explicit
output/archive or SDK/output directories, reject existing outputs, and use
fresh private CLI/NuGet homes with local-only feeds. One-time transport URLs
are confined to a separate private staging wrapper and are not reproduction
inputs. Native host, published apphost and local tool shim must be RISC-V ELF.
This replay checks C#, F#, JSON/Regex generators, Razor HTTP, both HTTP.sys
fail-fast overloads, NuGet pack/restore, publish/apphost and tool/shim execution.
