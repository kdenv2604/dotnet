# Reproducible Debian 13 RISC-V64 build recipes

This directory records the community .NET/ASP.NET 10.0.16 and SDK build work.
The current branch's version-specific directory contains the exact tested
vendor patches, original source/bootstrap/package digests, clean preparation
driver, parameterized build wrapper, accepted output ledger and English recipe.
It also preserves actual preparation checks and rejection controls. Original
licenses apply; no private signing keys, credentials or user data belong here.

`prepare.py` has no historical drive letters, VM serial ports or download URLs
embedded in its execution path. It accepts explicit local inputs and a fresh
empty work directory. `INPUTS.json` supplies the exact upstream URLs and pinned
digests; verify them before use. The original signed Debian mirror/configured
sysroot and independent cross-JIT recipes are preserved with the checked release
evidence. Historical executed VM paths in evidence identify that run and are
not requirements for another host.

The current public preparer was exercised from fresh source, SDK and package
extractions for both SDK116 and SDK405. SDK115's 5,030 installed files and
SDK404's 4,907 installed files matched their original archives. The prepared
source digests match the accepted builds. Reapplying patches, changing patch
bytes and supplying a wrong bootstrap archive were rejected without changing
prepared sources or beginning extraction of the invalid input. Those recipe
checks do not claim a second complete product build.

Use the source in `version-gate` for mandatory full SDK/PSB managed-version
checks. The complete reference-API/nullable/forwarder acceptance policy and
validator sources, official baseline inputs, controls and actual reports are
preserved in the release evidence bundle. Require all of them as well as native
identity checks and actual Debian13 RISC-V64 smoke/workflow execution before
accepting a new build. Do not equate a preparation result or successful F# stage
with a complete SDK.

The accepted archive digests are immutable. Changes to a recipe or a later
upstream patch do not retroactively describe how those archives were built.
Keep the executed scripts, declared vendor patches and any later improvements
distinct. Source publication alone does not publish or authenticate binary
releases: those require the two existing BlockPost release signatures over the
exact release manifest, verification of those signatures, and archive hashes
matching the accepted ledger.
