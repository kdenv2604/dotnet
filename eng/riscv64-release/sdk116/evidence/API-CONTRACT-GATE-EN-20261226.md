# API acceptance for the RISC-V SDK port

Denis approved this policy on 26 December 2026: retain strict API structure and
other-attribute checks, compare nullable annotations by their decoded meaning,
and preserve compiler-generated attribute differences in the diagnostic report.

The original unfiltered trial8 comparison remains preserved. Its 34 forward
diagnostics did not imply 34 missing APIs: the public API backport restored the
missing types, while raw compiler encoding and one stable Obsolete message
still differed.

Roslyn documents that `NullableContextAttribute` is optional and compresses
nullable metadata. Different attribute placement can represent the same nullable
contract. See the [Roslyn nullable metadata specification](https://github.com/dotnet/roslyn/blob/main/docs/features/nullable-metadata.md).
The synthetic representation probe independently demonstrated this: private
implementation and property accessor changes preserved the decoded public
contract but failed the original raw-attribute comparison. A real `string?` to
`string` change was detected separately.

## Required checks

`invoke-api-contract-gate-20261226.py` runs all three checks and fails if any
fails:

1. Strict APICompat left to right with `EnableStrictMode=true` and
   `EnableRuleAttributesMustMatch=true`.
2. The same strict check in the reverse direction.
3. `NullableContracts`, which imports metadata with the official SDK's Roslyn
   and compares externally visible nullable contracts, including accessors,
   nested generic/array/pointer types, base/interface arguments, and type/method
   generic constraints.

Only `NullableAttribute`, `NullableContextAttribute`, and
`CompilerGeneratedAttribute` are omitted from the first two raw attribute
comparisons. Nullable meaning is checked by the third component. The tool also
runs and saves an **unfiltered** strict comparison, including the compiler
attributes, as a diagnostic. Input/tool hashes and every exit status are saved.
No assembly identity, signing, Obsolete, platform-support, or missing-member
check is suppressed. The SDK's supported
[attribute-exclusion mechanism](https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props#apicompatexcludeattributesfile)
is used in the small comparison project; SDK files are not modified.

## Validation evidence

The nullable checker built with zero warnings/errors. It compared all **26,699**
visible declarations in each of the 140 official and actual trial8 ASP.NET
reference assemblies: no missing, extra, or changed decoded nullable contract.
Controls detected real changes to simple nullability, nested generic and array
elements, method parameters, base-type arguments, type/method constraints, and
delegate return types. The representation-only control and self-comparison pass.

The combined gate also rejects changes to an Obsolete message, a platform
attribute, and a public property. Actual trial8 still fails exactly the stable
`GetIISServerVariable` Obsolete message in both directions. The isolated stable
source candidate removes that message difference; because its diagnostic DLL
is unsigned, the strict gate **correctly rejects its public key token** with
CP0003. The first test driver mistakenly expected this unsigned diagnostic to
pass the whole gate. The expectation was corrected after reviewing the saved
results and log hashes; the original logs remain, and the identity check was
not changed. This candidate DLL must never be copied into an SDK.

The stable-message source patch must instead be applied before the normal full
SDK build. That resulting signed-identity reference set must pass the combined
gate. Passing this API component does not replace version checks, archive
verification, or execution tests in the RISC-V emulator.

## Replay

Build `nullable-contracts-20261226/NullableContracts.csproj` with the pinned
official SDK 10.0.405, its local NuGet.Config, and no package feeds. The
parameterized gate requires explicit paths:

```text
python3 invoke-api-contract-gate-20261226.py \
  --sdk-root OFFICIAL_SDK405 \
  --left OFFICIAL_REFERENCE_DIRECTORY \
  --right CANDIDATE_REFERENCE_DIRECTORY \
  --core CORE_REFERENCE_DIRECTORY \
  --nullable-tool BUILT_NullableContracts.dll \
  --output NEW_REPORT_DIRECTORY
```

The original control helpers use the preserved historical workspace layout.
They are evidence and test harnesses, rather than a replacement for the
parameterized gate. Reports live in `nullable-contract-controls-20261226` and
`api-contract-gate-controls-20261226`; the latter includes
`controls-results-reviewed.json` with the corrected unsigned-DLL expectation.

## Actual trial9 result and core forwarding scope

On 27 December 2026 the full signed-identity trial9 reference sets passed the
required gates. ASP.NET: 140 assemblies, 26,699 public/protected declarations.
Core: all 167 pack assembly identities and type-forwarding maps match; the 107
assemblies containing public declarations pass strict forward/reverse API and
decoded nullable checks for 70,380 declarations. No diagnostic DLL is installed
in the product. The earlier trial8 result remains failed and is not promoted.

The initial whole-core APICompat harness tried resolving forwarded optional
NuGet types (for example System.Security.Permissions). Their implementation
assemblies are not shipped in this reference pack. Silently ignoring resolver
failures, inventing fake implementation DLLs or adding an unrelated package
baseline would obscure the scope. Instead `ReferencePackManifest` reads every
pack assembly's full binding identity/public key/culture/flags/version,
ReferenceAssembly marker, public-definition count and complete ExportedType
map. Nested forwarded types are keyed by their qualified parent chain. It
rejects unsupported export forms and unknown export custom attributes.

All 60 forwarder-only facades have no public declarations to compare. Their
complete mapping and identity comparison is mandatory. The remaining 107
assemblies go through the ordinary strict/nullable gate with all core pack
assemblies available as dependencies. Optional NuGet implementation APIs are
outside this SDK reference pack; their target identities are still compared.
A positive nested-forwarder fixture passes and a retargeted dependency-version
negative fails. Self comparison passes. The original resolver-failure report
and first nested-name-collision failure are preserved as harness history.

The nullable import fix gives a primary assembly precedence over a same-named
dependency. This prevents duplicate imports when the core pack is both the
comparison target and dependency directory. Core-self (70,380 declarations),
the ASP.NET regression (26,699), a representation-only positive and a genuine
nullable negative passed their expected outcomes. One initial control was
started before its new validator build ended and ran the old DLL; that failed
log remains. The reviewed r3 controls ran after build completion.

The manifest tool has a portable positional CLI:

```text
dotnet ReferencePackManifest.dll OFFICIAL_CORE ACTUAL_CORE NEW_MANIFEST_REPORT
```

Use the returned `declarationAssemblies` list to stage the left/right declared
API sets; the tool rejects identity/forwarding differences before acceptance.
Run the parameterized gate above on these two directories with `--core` set to
the complete official core pack, then on the complete ASP.NET sets. Preserve
the complete manifest report and the gate's raw unfiltered diagnostics.
`check-reference-forwarding-and-trial9-api-20261227.py` records the exact tested
invocations and baseline hashes; its workspace paths are historical staging
locations. The final report is
`sdk116-trial9-reference-api-r2-20261227/results.json` in the verification bundle.
