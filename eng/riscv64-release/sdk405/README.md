# Debian 13 RISC-V64: SDK 10.0.405

This branch preserves the exact two vendor source patches used by the accepted
27 December 2026 SDK build. The archives passed the recorded Debian 13 RISC-V64
QEMU checks. This is a community build, not a Microsoft binary release.
Physical hardware, Microsoft's complete test matrix and bit-identical
reproduction on a second machine are not claimed.

`SOURCE-PROVENANCE.json` pins upstream VMR revision
`13555f31c663b9fca05fc48a172e8be68c334d5c`, the original source archive, both
patches and accepted source-file digests. Source archive SHA-256:
`d5dfaa02c1b55af6ef5be5d19c46499cb76dbb721fbaa9d76527cb46e0640fe9`.
Vendor patches are additional to the declared upstream base.

## Changes and shared components

The SDK redist patch explicitly orders the four SDK layout projects consumed
by `PublishNetSdks`. The Arcade JobMonitor patch selects `NetCurrent` only for
source-only builds; ordinary builds retain `NetMinimum`. These are the exact
tested source changes, not a later replacement with an equivalent-looking fix.

F# already contains the upstream XLF-regeneration fix in this VMR revision.
Do not add another translation patch. Runtime and ASP.NET are upstream shared
repositories in this SDK feature band: they are consumed from the newly
accepted SDK116 PSB, SHA-256
`e3990bc4ae3c160c6b3093c487da723cf0396a74fd0abde12fad9d4b4343d682`.
Its 363 packages were built and checked using the independent official SDK115
bootstrap chain. The shared runtime's four native members are byte-identical
to the accepted SDK116 runtime and keep that build's original source/version
identity. Do not rewrite them to claim the SDK405 VMR or build date.

This explicit binary shared-components dependency is part of the recipe.
Neither AOSC, a rejected intermediate SDK116 nor an inherited NuGet cache is
used. All upstream licenses remain applicable.

The shared runtime's HTTP.sys fail-fast implementation is also covered by the
[.NET 10 regression replay](https://github.com/kdenv2604/dotnet/tree/linux-riscv64-10.0.16-verified/eng/riscv64-release/sdk116/validation/http-sys)
and [upstream servicing PR #71364](https://github.com/dotnet/aspnetcore/pull/71364),
which targets `release/10.0`. The additional tests leave the accepted shared
PSB and SDK405 archive bytes unchanged.

## Preparation and build

Use a new unprivileged Debian 13 x64 build directory, the original source tar,
official Linux x64 SDK 10.0.404, official centos.10-x64 PSB 10.0.404 and the ten
official NuGet additions listed with original URLs/digests in `INPUTS.json`.
Keep the original archives intact. The accepted PSB116 is a separate required
shared input. Create an empty writable work directory with at least 60 GiB free.
The build used 4 CPUs, 4 GiB RAM, 8 GiB swap and one worker.

The portable preparer downloads nothing and refuses root execution. It checks
all archive/package digests, verifies each installed SDK file against its
original archive member, records the 370 original PSB files, and rejects
conflicting package names instead of overwriting them. It prepares fresh
source and private CLI/NuGet homes with upstream's automatic bootstrap and
prebuilt downloads disabled, then applies the exact patches with `git apply
--check` and verifies the accepted source digests.

```bash
python3 ../prepare.py --kit "$PWD" \
  --source-archive OFFICIAL_SOURCE_TAR --sdk-archive OFFICIAL_SDK404_TAR \
  --psb-archive OFFICIAL_PSB404_TAR --nuget-dir PINNED_NUPKG_DIRECTORY \
  --shared-archive ACCEPTED_SDK116_PSB_TAR --work NEW_EMPTY_WORK_DIRECTORY
```

The work directory receives `source`, `sdk`, `packages`, `shared`, private
`home` and provenance reports. The target sysroot and independent cross-JIT
are the same checked inputs as the SDK116 recipe: the configured 213-package
Debian 13 root and the JIT built from original runtime revision
`e90aefe1c96f1632dd6892fb72fc179ef60d64a6` using official SDK115 metadata tools.
The evidence preserves their independent bootstrap/debootstrap recipes, signed
package indexes and inventories. Do not substitute an old configured sysroot.
Mount the actual sysroot at a separate read-only `ro,nosuid,nodev,noexec` bind
mount, then run the exact parameterized build wrapper:

```bash
bash build.sh --allow-clean SOURCE_DIR SDK404_DIR PACKAGES_DIR SHARED_DIR \
  READ_ONLY_SYSROOT_MOUNT CROSSJIT_DIR FRESH_BUILD_HOME \
  3a502f22ccd171b26c0f87747f1f2948c9544c12ad2349c98300e45cbb10ee5b \
  20261227.1
```

Preparation and build set `DotNetUseShippingVersions=true` and
`OfficialBuildId=20261227.1` in the clean environment; the build also passes
both explicit MSBuild properties. Upstream adds 100 to the repository build
revision, producing `20261227.101`. Preserve those original results. The
shipping inputs select proper product versions before compilation; the final
version scan additionally rejects development markers such as `42.42.42.42`.

## Acceptance and evidence

The accepted build took 00:22:44.53 with zero warnings and zero errors. Early
actual F#/Roslyn exports passed 204/634 managed-image checks. Full SDK/PSB
scans read 2,806/4,475 managed images with zero forbidden versions and zero
read errors; archive digests before and after the checks match.

All 167 core binding identities and forwarder maps passed. Strict API checks
in both directions and decoded nullable-contract checks covered 107 core
declaration assemblies / 70,380 declarations and 140 ASP.NET references /
26,699 declarations. The tools and exclusions match the previously accepted
SDK116 proof. Raw compiler-attribute diagnostics are retained; no diagnostic
DLL replaced a product assembly.

The actual SDK ran C#, F#, JSON/Regex generators, Razor HTTP, both HTTP.sys
failure paths, local NuGet pack/restore, publish/native apphost and local tool
shim workflows in Debian 13 RISC-V64 QEMU with fresh private homes and local
feeds. Native host, apphost and shim were verified as RISC-V ELF. Three
intentional obsolete/platform warnings from the HTTP.sys negative test are
distinct from the zero-warning SDK build.

The failed first guard and the postbuild evidence-packaging filename error are
preserved in the evidence. Neither is represented as a successful run. The
corrected second guard checks the real nonempty Shipping exports and propagates
checker failures; the complete SDK/PSB checks remain mandatory. The final
evidence r2 repackaged the already successful reports with unchanged product
hashes. The portable emulator replay accepts explicit archive/output paths and
uses no historical transfer URL.

Verify the release manifest's two signatures with independently trusted
BlockPost release public keys before installing an archive. Checksums beside
the archive alone do not authenticate it. Source publication alone is not a
signed binary release.
