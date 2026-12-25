#!/bin/bash
# Build the iOS 27.2 root for the OnePlus 7 Pro: an HFS+ volume for its partition ios27 (81.42 GiB; the last 4 MiB + 4 KiB
# stay free for the kernel log). Writes nothing to the phone.
#   RESEARCH=DIR FW=DIR METAL_BUNDLE=DIR bash ios/guacamole-mkroot.sh      -> RESEARCH/ios27-root-guacamole.simg
# RESEARCH      the iOS 27.2 tars, overlays and extras/ (ProjectRelish scripts/ios/mkios27root-mac.sh says which)
# FW            this phone's firmware tree (default RESEARCH/extras/fw)
# METAL_BUNDLE  relish-gpu's out/m5-plugin-ios27/NativeAdrenoMetal.bundle (default)
# Build the programs first: sh ../relish-userland/ios/build.sh. Needs sudo. The result holds the phone's modem data
# (IMEI): never share it.
set -euo pipefail
top=$(cd "$(dirname "$0")/../.." && pwd)
R=${RESEARCH:?set RESEARCH to the folder with the iOS 27.2 tars}
[ -f "$R/os-root.tar" ] || { echo "no os-root.tar in $R" >&2; exit 1; }
IOS27_RESEARCH=$R ROOT_NAME=ios27-root-guacamole EXTRAS_FW=${FW:-$R/extras/fw} \
	USERLAND_OUT=${USERLAND_OUT:-$top/relish-userland/ios/out} \
	METAL_BUNDLE=${METAL_BUNDLE:-$top/relish-gpu/out/m5-plugin-ios27/NativeAdrenoMetal.bundle} \
	bash "$top/ProjectRelish/scripts/ios/mkios27root-mac.sh" "${SIZE:-81g}"
echo "flash (erases the iOS that is on ios27): fastboot flash -S 512M ios27 $R/ios27-root-guacamole.simg"
