# Debian 13 RISC-V64: .NET 10.0.16 and SDK 10.0.116

This branch preserves the exact six vendor source patches used by the accepted
27 December 2026 build. It is an independent community build, not a Microsoft
binary release. The product archives passed the recorded Debian 13 RISC-V64
QEMU checks. Physical hardware and Microsoft's complete test matrix were not
tested. A second bit-identical build is not claimed.

`SOURCE-PROVENANCE.json` pins the official VMR base, the original source archive,
patch bytes in application order, build identity and accepted source-file
digests. The changed product sources in this branch match those patches. The
vendor patches are additional changes to the upstream base; they are not
represented as changes already present in Microsoft's original commit.

## Source changes

1. Arcade JobMonitor uses `NetToolMinimum`, so a source-only build selects the
   current tool runtime on architectures lacking the older apphost. Ordinary
   builds retain Arcade's existing minimum-tool framework selection.
2. SDK redist explicitly depends on the four SDK layout projects that
   `PublishNetSdks` consumes. Packaging waits for their outer builds.
3. F# disables XLF regeneration after the Arcade targets import in source-only
   builds. This preserves the checked-in translations; it does not suppress
   other compiler errors or regenerate stale translations silently.
4. The ASP.NET source-build public-API backport from dotnet/aspnetcore#66588
   restores HTTP.sys declarations and enables the existing public API analyzer.
5. Both HTTP.sys builder overloads immediately throw
   `PlatformNotSupportedException("HTTP.sys is unavailable in this .NET build.")`
   in the source-build stub. A caller's configuration callback is not invoked.
6. The IIS stub keeps the stable upstream Obsolete message. Its behavior is
   unchanged.

The patches do not change cryptographic algorithms, signature verification or
BlockPost protocol timeouts. All upstream licenses remain applicable.

## Reproduce the accepted source tree

Use a new unprivileged Debian 13 x64 build directory and the original source
archive at VMR revision `70751fcf866e05a69b085a8d9e233b5da81aef80`.
Check its SHA-256 before extraction:

```text
bca3b081fa323619f9a567e1f4152e775c370d2f3204a43846e3ee75e39d5910
```

Extract with `tar --strip-components=1 --no-same-owner --no-same-permissions`
into a new empty directory. Run `apply-patches.py --source SOURCE_DIR` from
this kit. Do not apply it to this branch's already-patched product sources.
The script checks every patch digest and checks each patch before application;
it then compares the accepted source-file digests. A failure is fatal. Keep
the failed tree/log for diagnosis and prepare a new tree for a retry.

The exact parameterized build wrapper is `build.sh`. Its shipping settings are
set in both the clean environment and the explicit top-level properties.
Use **OfficialBuildId=20261226.1** for this recipe. Upstream deliberately adds
100 to the repository build revision, producing `20261226.101`; do not edit
binary version strings to undo this. SDK/runtime product versions remain
10.0.116/10.0.16. Reproducible inputs and the source/version contract are the
goal here; identical timestamps or archive bytes are not asserted.

The bootstrap must be the official Linux x64 SDK 10.0.115 and the official
centos.10-x64 PSB 10.0.115. No AOSC SDK or previous local SDK116 is an input.
Keep the original PSB intact and add only the explicitly pinned NuGet packages
listed in `INPUTS.json`: ILAsm, ILDAsm, .NET Runtime, ASP.NET Runtime and Crossgen2
10.0.15, plus PublicApiAnalyzers 3.3.3. An additional audit compared the actual
accepted PSB directory against the original archive: all 369 original files
are unchanged, and precisely these six additions produce 375 files.
Start with fresh SDK/source extraction and
private CLI, NuGet and build homes; avoid inherited caches and tool paths.
The build host used 4 CPUs, 4 GiB RAM, 8 GiB swap and one worker. Reserve at
least 60 GiB free before preparing a build, and monitor disk space throughout.

The target sysroot is the clean, configured 213-package Debian 13 RISC-V tree
created with unmodified debootstrap 1.0.141 and the original signed repository
indexes. The release evidence contains the mirror, package manifest, recipe,
content/link/mode/ownership inventory and normalization report. Its 18,237-entry
inventory has SHA-256
`e75ce8040fc0fd78caa9782b5ec3dee79628a711b0e5156cd98063301603d716`.
Mount the actual sysroot at a separate read-only `ro,nosuid,nodev,noexec` bind
mount; do not copy files from an older configured sysroot.

The independently bootstrapped x64-to-RISC-V cross-JIT comes from original
runtime revision `e90aefe1c96f1632dd6892fb72fc179ef60d64a6`. Its version task
was built with the official SDK115, without local SDK116 inputs. The JIT file
SHA-256 is
`3a502f22ccd171b26c0f87747f1f2948c9544c12ad2349c98300e45cbb10ee5b`.
Its complete standalone recipe and controls are retained in the evidence.

The portable preparer performs fresh extraction, verifies the installed SDK
against every original archive member, records the unmodified PSB members,
adds only the pinned packages, and runs upstream preparation followed by the
exact patch sequence. Run it as an unprivileged user with a new empty writable
work directory; it downloads nothing:

```bash
python3 ../prepare.py --kit "$PWD" \
  --source-archive OFFICIAL_SOURCE_TAR --sdk-archive OFFICIAL_SDK115_TAR \
  --psb-archive OFFICIAL_PSB115_TAR --nuget-dir PINNED_NUPKG_DIRECTORY \
  --work NEW_EMPTY_WORK_DIRECTORY
```

The preparer sets `DotNetUseShippingVersions=true` and
`OfficialBuildId=20261226.1`, and invokes `prep-source-build.sh --no-sdk
--no-bootstrap --no-artifacts --no-prebuilts` with the explicit official SDK and
prepared packages. It creates `source`, `sdk`, `packages` and private `home`
directories under the requested work directory. Mount the sysroot separately,
then run:

```bash
bash build.sh --allow-clean SOURCE_DIR SDK115_DIR PACKAGES_DIR \
  READ_ONLY_SYSROOT_MOUNT CROSSJIT_DIR FRESH_BUILD_HOME \
  3a502f22ccd171b26c0f87747f1f2948c9544c12ad2349c98300e45cbb10ee5b \
  20261226.1
```

Preparation and build must receive the same shipping settings and identity.
The detailed accepted recipe and actual preparation/launch scripts are
retained in the release evidence. Local historical VM paths in those logs
identify the executed run; they are not required paths for another machine.

## Acceptance and release discipline

The accepted build took 01:04:34.80, with zero warnings and zero errors. Full
version scans read 2,925 SDK and 4,451 PSB managed images, with no forbidden
development versions and no read errors. Native host/runtime/JIT members are
ELF64 RISC-V and retain their original upstream-base/build identities. The
shipping-version inputs prevent `42.42.42.42`; a final scan additionally rejects
it. Passing a scan never authorizes substituting binaries or rewriting metadata.

All 167 core binding identities and forwarder maps passed. Strict API checks
in both directions and decoded nullable-contract checks covered 107 core
declaration assemblies / 70,380 declarations and 140 ASP.NET references /
26,699 declarations. Raw compiler-attribute diagnostics are retained under the
explicitly approved API policy. No diagnostic assembly replaced a product.

The actual archive ran C#, F#, JSON/Regex generators, Razor HTTP, both HTTP.sys
failure paths, local NuGet pack/restore, publish/native apphost and local tool
shim workflows in Debian 13 RISC-V64 QEMU with fresh private homes and local
feeds. Separate runtime layouts also ran without an SDK. Three expected
obsolete/platform warnings in the HTTP.sys negative test are recorded
separately from the zero-warning SDK build.

Archive names, SHA-256 digests and complete reports belong to the immutable
release manifest/evidence. Verify the release manifest's two signatures with
independently trusted BlockPost release public keys before installing an
archive. Do not treat a checksum downloaded beside an archive as authentication.
Source publication alone is not a signed binary release.

Additional HTTP.sys regression coverage and a portable before/after replay are
in [validation/http-sys](validation/http-sys/README.md). The upstream proposal
targets ASP.NET Core `release/10.0`. These tests were added after the accepted
build; the six product-source patches, accepted source hashes and archive bytes
remain unchanged.
