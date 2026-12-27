#!/usr/bin/env bash
set -euo pipefail

export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1 DOTNET_PROCESSOR_COUNT=1
[[ $# == 2 ]]
base=$(realpath -m -- "$1")
archive=$(realpath -e -- "$2")
test ! -e "$base"
mkdir -p "$base/dotnet"
tar -xzf "$archive" -C "$base/dotnet"
export DOTNET_ROOT="$base/dotnet" PATH="$base/dotnet:$PATH"
export DOTNET_CLI_HOME="$base/cli-home" NUGET_PACKAGES="$base/packages"
export DOTNET_GENERATE_ASPNET_CERTIFICATE=false DOTNET_ADD_GLOBAL_TOOLS_TO_PATH=false
export DOTNET_MULTILEVEL_LOOKUP=0 DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE=true
mkdir -p "$DOTNET_CLI_HOME" "$NUGET_PACKAGES"
test "$(dotnet --version)" = '10.0.405'
dotnet --info
file "$base/dotnet/dotnet" | tee "$base/dotnet-native.txt"
grep -Fq RISC-V "$base/dotnet-native.txt"
cat > "$base/NuGet.Config" <<'EOF'
<configuration><packageSources><clear /></packageSources></configuration>
EOF

dotnet new console -o "$base/csharp" --no-restore
cat > "$base/csharp/Program.cs" <<'EOF'
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;

string json = JsonSerializer.Serialize(new TrialData(42), TrialJsonContext.Default.TrialData);
if (!Checks.ExpectedValue().IsMatch(json))
    throw new Exception($"Unexpected generated JSON: {json}");
Console.WriteLine("GENERATORS_OK " + json);

internal record TrialData(int Value);
[JsonSerializable(typeof(TrialData))]
internal partial class TrialJsonContext : JsonSerializerContext { }
internal static partial class Checks
{
    [GeneratedRegex("\\\"Value\\\":42")]
    internal static partial Regex ExpectedValue();
}
EOF
dotnet restore "$base/csharp" --configfile "$base/NuGet.Config"
dotnet build "$base/csharp" --no-restore -m:1
dotnet run --project "$base/csharp" --no-build

dotnet new console -lang F# -o "$base/fsharp" --no-restore
dotnet restore "$base/fsharp" --configfile "$base/NuGet.Config"
dotnet build "$base/fsharp" --no-restore -m:1
dotnet run --project "$base/fsharp" --no-build
echo FSHARP_CONSOLE_OK

dotnet new razor -o "$base/razor" --no-restore
dotnet restore "$base/razor" --configfile "$base/NuGet.Config"
dotnet build "$base/razor" --no-restore -m:1
dotnet "$base/razor/bin/Debug/net10.0/razor.dll" --urls http://127.0.0.1:48982 > "$base/razor-server.log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for _ in $(seq 1 120); do
    if curl --fail --silent --noproxy '*' http://127.0.0.1:48982/ > "$base/razor-response.html"; then
        break
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
        cat "$base/razor-server.log" >&2
        exit 1
    fi
    sleep 1
done
grep -q '<html' "$base/razor-response.html"
echo RAZOR_HTTP_OK
kill "$pid"
wait "$pid" || true
trap - EXIT
dotnet new console -o "$base/httpsys" --no-restore
cat > "$base/httpsys/httpsys.csproj" <<'PROJECT'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup><OutputType>Exe</OutputType><TargetFramework>net10.0</TargetFramework><Nullable>enable</Nullable></PropertyGroup>
  <ItemGroup><FrameworkReference Include="Microsoft.AspNetCore.App" /></ItemGroup>
</Project>
PROJECT
cat > "$base/httpsys/Program.cs" <<'BEHAVIOR_TEST'
#nullable enable

using System;
using System.Runtime.CompilerServices;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

public static class BehaviorTests
{
    public static int Main()
    {
        bool withoutOptionsPassed = CheckOverload(withOptions: false);
        bool withOptionsPassed = CheckOverload(withOptions: true);
        return withoutOptionsPassed && withOptionsPassed ? 0 : 1;
    }

    private static bool CheckOverload(bool withOptions)
    {
        const string expectedMessage = "HTTP.sys is unavailable in this .NET build.";
        string name = withOptions ? "UseHttpSys(options)" : "UseHttpSys()";
        var builder = new GuardedHostBuilder();
        bool callbackCalled = false;
        Exception? error = null;

        try
        {
            if (withOptions)
            {
                WebHostBuilderHttpSysExtensions.UseHttpSys(builder, _ => callbackCalled = true);
            }
            else
            {
                WebHostBuilderHttpSysExtensions.UseHttpSys(builder);
            }
        }
        catch (Exception ex)
        {
            error = ex;
        }

        if (error?.GetType() != typeof(PlatformNotSupportedException) ||
            error?.Message != expectedMessage ||
            callbackCalled || builder.FirstCall != null)
        {
            Console.Error.WriteLine(
                $"{name} failed: expected PlatformNotSupportedException, " +
                $"actual exception: {error?.GetType().FullName ?? "none"}, " +
                $"expected message: '{expectedMessage}', " +
                $"actual message: '{error?.Message ?? "none"}', " +
                $"callback called: {callbackCalled}, " +
                $"first builder call: {builder.FirstCall ?? "none"}.");
            return false;
        }

        return true;
    }

    // Record every attempted interaction and prevent host configuration or startup.
    private sealed class GuardedHostBuilder : IWebHostBuilder
    {
        public string? FirstCall { get; private set; }

        private InvalidOperationException UnexpectedCall([CallerMemberName] string method = "")
        {
            FirstCall ??= method;
            return new InvalidOperationException($"Unexpected call to IWebHostBuilder.{method}.");
        }

        public IWebHost Build() => throw UnexpectedCall();

        public IWebHostBuilder ConfigureAppConfiguration(
            Action<WebHostBuilderContext, IConfigurationBuilder> configureDelegate) => throw UnexpectedCall();

        public IWebHostBuilder ConfigureServices(
            Action<IServiceCollection> configureServices) => throw UnexpectedCall();

        public IWebHostBuilder ConfigureServices(
            Action<WebHostBuilderContext, IServiceCollection> configureServices) => throw UnexpectedCall();

        public string? GetSetting(string key) => throw UnexpectedCall();

        public IWebHostBuilder UseSetting(string key, string? value) => throw UnexpectedCall();
    }
}
BEHAVIOR_TEST
dotnet restore "$base/httpsys" --configfile "$base/NuGet.Config"
dotnet build "$base/httpsys" --no-restore -m:1
dotnet run --project "$base/httpsys" --no-build
echo HTTP_SYS_BEHAVIOR_OK
echo SDK405_TRIAL2_SMOKE_OK
