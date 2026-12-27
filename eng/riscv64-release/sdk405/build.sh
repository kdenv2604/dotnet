#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 10 || $1 != --allow-clean ]]; then
    printf '%s\n' 'Usage: source-build.sh --allow-clean SOURCE SDK PACKAGES SHARED SYSROOT JIT HOME JIT_SHA256 BUILD_ID' >&2
    exit 2
fi
source_dir=$(realpath -e -- "$2")
sdk=$(realpath -e -- "$3")
packages=$(realpath -e -- "$4")
shared=$(realpath -e -- "$5")
sysroot=$(realpath -e -- "$6")
jit=$(realpath -e -- "$7")
build_home=$(realpath -e -- "$8")
expected_jit=$9
build_id=${10}
[[ $build_id =~ ^20[0-9]{6}\.[0-9]{1,3}$ && $expected_jit =~ ^[0-9a-f]{64}$ ]]
[[ -x $sdk/dotnet && -f $source_dir/build.sh && $sysroot != / ]]
[[ -f $shared/System.Text.Json.10.0.16.nupkg ]]
printf '%s  %s\n' "$expected_jit" "$jit/libclrjit_unix_riscv64_x64.so" | sha256sum --strict -c -
options=$(findmnt -rn -M "$sysroot" -o OPTIONS)
for flag in ro nosuid nodev noexec; do
    [[ ,$options, == *,$flag,* ]] || { printf 'Missing sysroot mount option: %s\n' "$flag" >&2; exit 1; }
done
# Separate child processes must receive shipping versions and the pinned build
# identity too. Keep the environment and explicit MSBuild properties aligned.
exec env -i PATH=/usr/bin:/bin LC_ALL=C HOME="$build_home" TMPDIR="$build_home" \
  DOTNET_ROOT="$sdk" DOTNET_CLI_HOME="$build_home" NUGET_PACKAGES="$build_home/packages" \
  ROOTFS_DIR="$sysroot" LD_LIBRARY_PATH="$jit" DOTNET_PROCESSOR_COUNT=1 \
  CMAKE_BUILD_PARALLEL_LEVEL=1 DotNetUseShippingVersions=true OfficialBuildId="$build_id" \
  DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1 \
  DOTNET_MULTILEVEL_LOOKUP=0 DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE=true \
  DOTNET_GENERATE_ASPNET_CERTIFICATE=false DOTNET_ADD_GLOBAL_TOOLS_TO_PATH=false \
  MSBUILDDISABLENODEREUSE=1 \
  /bin/bash -c '
    set -euo pipefail
    cd -- "$1"
    exec ./build.sh --source-only --clean-while-building --with-sdk "$2" --with-packages "$3" \
      --with-shared-components "$4" --arch riscv64 --rid linux-riscv64 \
      --source-repository https://github.com/dotnet/dotnet \
      --source-version 13555f31c663b9fca05fc48a172e8be68c334d5c \
      /p:DotNetUseShippingVersions=true /p:OfficialBuildId="$5" \
      /p:DotNetBuildSharedComponents=false /maxcpucount:1
  ' -- "$source_dir" "$sdk" "$packages" "$shared" "$build_id"
