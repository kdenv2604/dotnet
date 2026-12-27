# SDK 10.0.116: independent-input release trial 9

Status: the complete trial9 build and the required version, reference-API and
Debian 13 RISC-V64 emulation checks **passed on 27 December 2026**. Archives,
checksums and evidence are saved in
`J:/Linux_Risk5/sdk-10.0.116-release-trial9-20261227`. GitHub publication and
upstream submissions remain separate work. This recipe supersedes historical
native/AOSC bootstrap drafts. The version remains **10.0.116**, as
explicitly agreed with the owner; runtime/ASP.NET product version is **10.0.16**.

## Inputs and changes

The official source archive SHA-256 is
`bca3b081fa323619f9a567e1f4152e775c370d2f3204a43846e3ee75e39d5910`;
VMR revision `70751fcf866e05a69b085a8d9e233b5da81aef80`, runtime revision
`e90aefe1c96f1632dd6892fb72fc179ef60d64a6`. The bootstrap is the official
Linux x64 SDK **10.0.115** and its official PSB, recorded in the existing
`sdk115-official-x64-inputs-provenance.md` and prior input manifests.
The selected x64 runtime/ASP.NET/Crossgen2 10.0.15 packages and
PublicApiAnalyzers 3.3.3 remain explicit, individually checked PSB additions.
An AOSC SDK or an earlier locally built SDK116 is not a bootstrap input here.

The original JobMonitor, SDK redist dependency-order, F# and ASP.NET public API
backport patches are retained. The explicit HTTP.sys exception is retained.
The sixth source patch restores the stable IIS Obsolete message; it does not
change UseIIS behavior. Its SHA-256 is
`f42c0c3f66f7adb993048ddeb2242838f120cd3613cdd8d6a41f47413d339106`.
Every patch is checked before application. The Windows-produced HTTP.sys patch
is normalized only from CRLF to LF and then checked against its canonical hash.

The native cross-JIT now comes from the independent fresh-source bootstrap:
SHA-256 `3a502f22ccd171b26c0f87747f1f2948c9544c12ad2349c98300e45cbb10ee5b`.
Its metadata generation uses the original version task/targets and official
SDK115, without any SDK116 source-built inputs. See
`CROSSJIT-STANDALONE-METADATA-EN-20261226.md` for exact sources and controls.

## Clean target sysroot

The 213 selected Debian 13 RISC-V package payloads were first independently
unpacked for diagnosis. That payload tree is **not** the build sysroot.
The actual build sysroot was then created by unmodified **debootstrap 1.0.141**
from a new local mirror of those exact packages, with
`--foreign --arch=riscv64 --variant=minbase --force-check-sig` and an explicit
independently verified Debian public keyring. Its native `sqv` verifier checked
the Release signature. The mirror preserves the original InRelease and full
Packages bytes; no repository metadata or signature was rewritten.

The second stage ran through registered RISC-V binfmt emulation. All 213 fully
configured package/version/architecture tuples match the frozen manifest.
No installed files, dpkg database, or untracked file from the old configured
sysroot was copied. Only checksum-verified package archives and signed indexes
were reused as inputs. A recorded policy-rc.d prevents daemon startup.

Normalization follows the original runtime rootfs recipe:
`chroot ROOTFS /usr/bin/symlinks -cr /usr`. It changed 51 link targets; before,
after and change manifests are preserved. Critical library/header paths stay
inside the root and libc is RISC-V 64-bit. A full content/link/mode/ownership
inventory has 18,237 entries and SHA-256
`e75ce8040fc0fd78caa9782b5ec3dee79628a711b0e5156cd98063301603d716`.
This records the exact input tree; timestamps and independent bit-for-bit
reproduction are not claimed. The completed trial9 build used this tree.
The full mirror, configured root and inventories are preserved in
`sysroot213-clean-offline-inputs-20261227.tar.gz`, not just the short metadata.

## Build invocation

`sdk116-release-trial9-source-build-20261226.sh` is parameterized and requires
the build identity as its ninth argument:

```bash
bash sdk116-release-trial9-source-build-20261226.sh --allow-clean \
  SOURCE_DIR OFFICIAL_SDK115_DIR VERIFIED_PSB_DIR \
  READ_ONLY_SYSROOT_MOUNT CROSSJIT_DIR BUILD_HOME \
  3a502f22ccd171b26c0f87747f1f2948c9544c12ad2349c98300e45cbb10ee5b \
  20261226.1
```

`DotNetUseShippingVersions=true` and `OfficialBuildId=20261226.1` are supplied
in the cleaned environment **and** as top-level MSBuild properties. Preparation
uses the same explicit identity. This prevents a later date or a separate
child process from introducing development marker versions. The existing
read-only mount and cross-JIT hash checks remain. No signing bypass is added.

Upstream `repo-projects/Directory.Build.props` deliberately adds **100** to the
build revision to avoid colliding with Microsoft builds. Thus the supplied
`20261226.1` becomes `20261226.101` for repository builds; PSB/symbol names end in
`servicing.26626.101` and native file versions are `10.0.1626.62701`. These are
the original build-system results. Do not rewrite binary version strings or
replace this with development-version inputs. SDK/runtime product versions
remain 10.0.116/10.0.16. Native binaries identify the declared VMR base
`70751fcf866e05a69b085a8d9e233b5da81aef80`; the independently built bootstrap JIT
identifies the original runtime revision listed above. The six vendor source
patches are additional provenance, not commits already present in that base.

The VM orchestration uses the recorded historical work directory
`/var/tmp/sdk116-input-N3z0BtJu`, with four CPUs, 4 GiB RAM and 8 GiB swap.
The x64 VM has no network interface. Preparation starts from a fresh archive
tree; the one-worker build uses a read-only sysroot bind mount. The exact
prepare/launch scripts and guest staging manifest are preserved. The disk
guard stops only this build below 8 GiB; the early System.Text.Json version
gate remains active. All unrelated VMs, including PowerPC, are outside its scope.

Guest services/logs:

```text
blockpost-sdk116-release-trial9-orchestrator-20261226.service
blockpost-sdk116-release-trial9-20261226.service
blockpost-sdk116-spaceguard9-20261226.service
sdk116-release-trial9-prepare.log
sdk116-release-trial9-build.log
sdk116-release-trial9-guard.log
```

The failed payload probe r1 stopped before package extraction because runuser
was absent from its cleaned PATH. R2 uses the absolute path and completed.
The deferred unused trial5 preparation and failed trial7 preparation were
removed only after confirming preserved inputs and no process references;
the active `version-gate-trial5` tools remain. Those failures and cleanup
are recorded, not silently rewritten as successful runs.

## Completed acceptance

The full build finished in **01:04:34.80**, with zero warnings and zero errors.
The early System.Text.Json gate and final space guard succeeded. The complete
version scan read **2,925 SDK** and **4,451 PSB** managed images, with zero
forbidden development-marker findings and zero read errors. Archive digests
before/after the scan and guest/host transfer digests match. The actual dotnet,
coreclr, JIT and hostfxr native binaries are RISC-V64 and have the expected
non-placeholder version/source identities.

The actual SDK's **167 core reference assemblies** passed complete binding
identity/forwarding-map checks. Its 107 assemblies containing declarations
passed strict API/attribute checks in both directions and decoded nullability
for **70,380 public/protected declarations**. The other 60 are forwarder-only
facades, whose complete mappings were checked directly. All **140 ASP.NET
reference assemblies**, **26,699 declarations**, passed strict and decoded
nullable checks. Raw compiler-attribute diagnostics are retained. The API
policy, controls and optional external-NuGet scope are documented in
`API-CONTRACT-GATE-EN-20261226.md`. No diagnostic DLL was substituted.

In Debian 13.8 RISC-V64 under QEMU TCG, the actual archive passed C#, F#,
JSON/Regex generators, Razor HTTP, both HTTP.sys fail-fast overloads, local
NuGet pack/restore, framework-dependent publish/native apphost execution and a
local .NET tool/shim install/execution. The smoke used fresh NuGet/CLI homes.
The HTTP.sys negative-behavior test intentionally produces three compiler
warnings for obsolete/Windows-only APIs, with no errors; these are not build
warnings in the SDK itself.

Separate core and ASP.NET runtime archives preserve unchanged SDK members,
their licenses and original metadata. Each file was checked against a content
ledger. Both minimal layouts have no SDK installed: the core archive ran the
published apphost, and the ASP.NET archive served the published Razor app over
HTTP in the same RISC-V emulator. See `runtime-packaging-content-ledger.json`.

The result is validated for the recorded emulation/smoke/API scope. Physical
hardware and the complete Microsoft test matrix were not tested. Independent
bit-for-bit reproduction in a second clean VM has not been demonstrated.
Publication/signing of release manifests and upstream PRs are still pending.

## Reproduction layout and evidence

Use the exact original official source archive, official SDK115/PSB115 and
declared four extra packages, not any earlier locally built SDK. The actual
preparation script checks the original PSB member manifest, every extra package,
the six patches and patched-file hashes before the build. Its historical
`work=/var/tmp/sdk116-input-N3z0BtJu` is a staging root: preserve the recorded
relative layout when relocating that root. `trial4-patches` is the name of the
retained three source-patch inputs, not permission to use rejected trial4
binaries. The full evidence archive includes these patches and the exact
preparation/launch/build/version-gate logs. The archived full sysroot mirror
and independent-JIT recipe provide the other inputs.

For acceptance, build both validator projects from their supplied source with
the pinned official Windows SDK405, then replay the parameterized gate in the
API document. The verification bundle contains the exact official baseline
manifests, actual candidate references, control fixtures and unfiltered reports.
`SHA256SUMS` and `STATUS.json` in the output directory identify the accepted
archives. Do not promote historical INTERMEDIATE candidates or silently reuse
their bootstrap/PSB outputs.
