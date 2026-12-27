#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 9 || $1 != --allow-clean ]]; then
    printf '%s\n' 'Usage: sdk116-cross-source-build-draft-20261226.sh --allow-clean SOURCE_DIR SDK_DIR PACKAGES_DIR SYSROOT_MOUNT CROSSJIT_DIR HOME_DIR CROSSJIT_SHA256 OFFICIAL_BUILD_ID' >&2
    exit 2
fi

source_dir=$(realpath -e -- "$2")
sdk_dir=$(realpath -e -- "$3")
packages_dir=$(realpath -e -- "$4")
sysroot=$(realpath -e -- "$5")
jit_dir=$(realpath -e -- "$6")
build_home=$(realpath -e -- "$7")
expected_jit=$8
official_build_id=$9
[[ $official_build_id =~ ^20[0-9]{6}\.[0-9]{1,3}$ ]]
[[ -d $source_dir && -d $sdk_dir && -d $packages_dir && -d $sysroot && -d $jit_dir && -d $build_home ]]
[[ -f $source_dir/build.sh && -x $sdk_dir/dotnet && -f $jit_dir/libclrjit_unix_riscv64_x64.so ]]
[[ $sysroot != / && $expected_jit =~ ^[0-9a-f]{64}$ ]]
printf '%s  %s\n' "$expected_jit" "$jit_dir/libclrjit_unix_riscv64_x64.so" | sha256sum --strict -c -

# The prepared sysroot must be a separate read-only mount, as in trial6.
if ! options=$(findmnt -rn -M "$sysroot" -o OPTIONS); then
    printf 'Sysroot is not a separate mount: %s\n' "$sysroot" >&2
    exit 1
fi
for flag in ro nosuid nodev noexec; do
    if [[ ,$options, != *,$flag,* ]]; then
        printf 'Sysroot mount is missing the %s option: %s\n' "$flag" "$sysroot" >&2
        exit 1
    fi
done

# Child builds start separate processes, so the shipping setting must be in
# the environment as well as on the top-level MSBuild command line. The
# explicit build identity also prevents the current date from changing versions.
exec env -i PATH=/usr/bin:/bin LC_ALL=C HOME="$build_home" TMPDIR="$build_home" \
  DOTNET_ROOT="$sdk_dir" DOTNET_CLI_HOME="$build_home" NUGET_PACKAGES="$build_home/packages" \
  ROOTFS_DIR="$sysroot" LD_LIBRARY_PATH="$jit_dir" DOTNET_PROCESSOR_COUNT=1 \
  CMAKE_BUILD_PARALLEL_LEVEL=1 DotNetUseShippingVersions=true OfficialBuildId="$official_build_id" DOTNET_CLI_TELEMETRY_OPTOUT=1 \
  DOTNET_NOLOGO=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1 DOTNET_MULTILEVEL_LOOKUP=0 \
  DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE=true DOTNET_GENERATE_ASPNET_CERTIFICATE=false \
  DOTNET_ADD_GLOBAL_TOOLS_TO_PATH=false MSBUILDDISABLENODEREUSE=1 \
  bash -c '
    set -euo pipefail
    cd -- "$1"
    exec ./build.sh --source-only --clean-while-building --with-sdk "$2" --with-packages "$3" \
      --arch riscv64 --rid linux-riscv64 \
      --source-repository https://github.com/dotnet/dotnet \
      --source-version 70751fcf866e05a69b085a8d9e233b5da81aef80 \
      /p:DotNetUseShippingVersions=true /p:OfficialBuildId="$4" /maxcpucount:1
  ' -- "$source_dir" "$sdk_dir" "$packages_dir" "$official_build_id"
