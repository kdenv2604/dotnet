# Reject development-marker versions before release

This is the source of the validator used for the accepted SDK116 and SDK405
archive checks. The matching existing tool binary and source checksum are
recorded in `ACCEPTED-SOURCE-IDENTITY.json`. It reads managed assembly
definitions and assembly references in PE images, NuGet/ZIP and TAR/TAR.GZ,
including nested archives. `42.42.42.42`, read errors, unsupported explicit
inputs and a scan containing no managed images fail the check. Native binaries
and symbols are not treated as managed PE images.

Copy this directory into a separate work directory outside the VMR checkout
so the tool does not inherit the VMR's own build properties/global.json. Build
with an official stable .NET 10 SDK and the supplied empty-feed NuGet.Config:

```bash
cd SEPARATE_VERSION_GATE_DIRECTORY
/path/to/official-sdk/dotnet build ReleaseVersionGate.csproj -c Release -m:1 \
  --configfile NuGet.Config
/path/to/official-sdk/dotnet bin/Release/net10.0/ReleaseVersionGate.dll \
  /path/to/actual-sdk.tar.gz /path/to/actual-psb.tar.gz
```

Require exit 0, a positive managed-image count, zero forbidden versions and
zero errors. Record archive hashes before and after the scan. Use the actual
shipping archives; a successful scan of an unrelated directory or one small
package is not acceptance of an SDK archive. Keep deliberate bad-version and
malformed-input controls outside all build inputs, caches and shipping output.

The build recipe separately sets shipping versions and the pinned build ID
before compilation, so the correct versions are generated in the first place.
This final gate is additional protection. It is not a substitute for source
provenance, reference-API compatibility, native identities, emulator execution
or signature verification, and never authorizes editing product binaries.
