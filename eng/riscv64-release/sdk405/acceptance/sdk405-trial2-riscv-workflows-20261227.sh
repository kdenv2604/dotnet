#!/usr/bin/env bash
set -euo pipefail
[[ $# == 2 ]]
sdk=$(realpath -e -- "$1")
work=$(realpath -m -- "$2")
[[ ! -e $work ]]
mkdir -m 700 "$work"
export DOTNET_ROOT="$sdk" PATH="$sdk:/usr/bin:/bin"
export DOTNET_CLI_HOME="$work/cli-home" NUGET_PACKAGES="$work/packages"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1 DOTNET_PROCESSOR_COUNT=1
export DOTNET_GENERATE_ASPNET_CERTIFICATE=false DOTNET_ADD_GLOBAL_TOOLS_TO_PATH=false
export DOTNET_MULTILEVEL_LOOKUP=0 DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE=true
mkdir -p "$DOTNET_CLI_HOME" "$NUGET_PACKAGES" "$work/feed" "$work/library" "$work/consumer" "$work/tool"
test "$(dotnet --version)" = '10.0.405'
cat > "$work/EmptyNuGet.Config" <<'CONFIG'
<configuration><packageSources><clear /></packageSources></configuration>
CONFIG
cat > "$work/LocalNuGet.Config" <<CONFIG
<configuration><packageSources><clear /><add key="local-only" value="$work/feed" /></packageSources></configuration>
CONFIG
cat > "$work/library/Library.csproj" <<'PROJECT'
<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net10.0</TargetFramework><PackageId>Sdk.Riscv.Probe.Library</PackageId><Version>1.0.0</Version></PropertyGroup></Project>
PROJECT
cat > "$work/library/Probe.cs" <<'CS'
namespace SdkProbe;
public static class Probe { public static string Value => "LOCAL_PACKAGE_OK"; }
CS
dotnet restore "$work/library/Library.csproj" --configfile "$work/EmptyNuGet.Config"
dotnet pack "$work/library/Library.csproj" --no-restore -c Release -o "$work/feed" -m:1
cat > "$work/consumer/Consumer.csproj" <<'PROJECT'
<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType><TargetFramework>net10.0</TargetFramework></PropertyGroup><ItemGroup><PackageReference Include="Sdk.Riscv.Probe.Library" Version="1.0.0" /></ItemGroup></Project>
PROJECT
cat > "$work/consumer/Program.cs" <<'CS'
System.Console.WriteLine(SdkProbe.Probe.Value);
CS
dotnet restore "$work/consumer/Consumer.csproj" --configfile "$work/LocalNuGet.Config"
dotnet publish "$work/consumer/Consumer.csproj" --no-restore --no-self-contained -c Release -o "$work/published" -m:1
file "$work/published/Consumer" | tee "$work/apphost-native.txt"
grep -Fq RISC-V "$work/apphost-native.txt"
"$work/published/Consumer" | tee "$work/published-output.txt"
grep -Fxq LOCAL_PACKAGE_OK "$work/published-output.txt"
echo LOCAL_PACKAGE_PUBLISH_APPHOST_OK
cat > "$work/tool/Tool.csproj" <<'PROJECT'
<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType><TargetFramework>net10.0</TargetFramework><PackAsTool>true</PackAsTool><ToolCommandName>sdk-riscv-probe</ToolCommandName><PackageId>Sdk.Riscv.Probe.Tool</PackageId><Version>1.0.0</Version></PropertyGroup></Project>
PROJECT
cat > "$work/tool/Program.cs" <<'CS'
System.Console.WriteLine("LOCAL_DOTNET_TOOL_OK");
CS
dotnet restore "$work/tool/Tool.csproj" --configfile "$work/EmptyNuGet.Config"
dotnet pack "$work/tool/Tool.csproj" --no-restore -c Release -o "$work/feed" -m:1
dotnet tool install Sdk.Riscv.Probe.Tool --version 1.0.0 --tool-path "$work/tool-bin" --configfile "$work/LocalNuGet.Config"
file "$work/tool-bin/sdk-riscv-probe" | tee "$work/tool-native.txt"
grep -Fq RISC-V "$work/tool-native.txt"
"$work/tool-bin/sdk-riscv-probe" | tee "$work/tool-output.txt"
grep -Fxq LOCAL_DOTNET_TOOL_OK "$work/tool-output.txt"
echo LOCAL_DOTNET_TOOL_SHIM_OK
echo SDK405_TRIAL2_WORKFLOWS_OK
