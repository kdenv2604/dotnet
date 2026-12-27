# Reproduce the .NET 10 HTTP.sys regression checks

The upstream servicing proposal is
[dotnet/aspnetcore#71364](https://github.com/dotnet/aspnetcore/pull/71364), targeting
**release/10.0**. Its test project compiles the complete source-build stub file
with Hosting.Abstractions and can run without native Windows HTTP.sys. The
same proposed test sources and solution registrations are included in this VMR
branch. The product stub itself already belonged to the accepted runtime16
build and is unchanged. These are additional tests after that accepted build;
they do not retroactively change its declared six-patch recipe or binary hashes.

The servicing branch has no stub file before the API backport. The behavior
baseline therefore means the restored API with the original no-op overloads,
not an executable stub in the unmodified servicing branch. Both cases fail
with no exception on that baseline and pass after the explicit exception.
The tests also require the exact message, an untouched strict builder mock
and an uninvoked options callback.

For the recorded standalone validation, install published stable SDK10.0.403
and Python3.11 or newer. The templates pin that SDK and public NuGet packages.
The helper takes explicit paths, checks the complete source/test hashes,
creates a new private work directory and never edits the repository files.
It generates the deliberately broken method bodies only inside its separate
baseline test directory. Do not copy that baseline into a product build/cache.

From a VMR checkout:

```bash
python3 eng/riscv64-release/sdk116/validation/http-sys/verify.py \
  --source-root /absolute/path/to/this-vmr-checkout \
  --source src/aspnetcore/src/Servers/HttpSys/src/SourceBuildStubs.cs \
  --tests src/aspnetcore/src/Servers/HttpSys/test/SourceBuildTests/WebHostBuilderHttpSysExtensionsTests.cs \
  --work /absolute/path/to/new-http-sys-check \
  --dotnet /absolute/path/to/stable-sdk/dotnet
```

For the component checkout, use its root and omit the `src/aspnetcore/` prefix
from the source and test paths. The helper rejects output inside the supplied
source root. Windows accepts the corresponding absolute paths and dotnet.exe.
The harness references the installed stable ASP.NET framework while excluding
its platform-server assembly from compilation, so the complete supplied stub
is exercised. It does not substitute a fragment or placeholder HttpSysOptions.
`RESULTS.json` records the first actual .NET10-source run. The replay writes its
own TRX/logs and results. Expect **two failing baseline cases and two passing
candidate cases**. The baseline failures are required regression controls.

The branch-native project and complete repository build use the servicing
repository's normal pinned toolchain and CI. The standalone run is narrower
than those checks; its result must not be reported as a complete upstream CI run.
The test project uses the servicing branch's `Reference` convention and enables
nullable annotations for the complete linked API stubs. The earlier CI failures
that exposed those two integration mistakes are retained in `RESULTS.json`;
neither reference-resolution checks nor nullable diagnostics were disabled.
The latest recorded CI attempt is still running, rather than a verified pass.
