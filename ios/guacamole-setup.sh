#!/bin/bash
# Put everything Relish has for iOS on a OnePlus 7 Pro that runs Relish's kernel (relish67 or later): sensors, hardware
# video, raise and tap to wake, faster Wi-Fi, sound clock, home screen fixes and the GPU driver. On the Mac:
#   bash ios/guacamole-setup.sh PHONE_IP [OTHER_PHONE_IP]     install; then reboot the phone
#   bash ios/guacamole-setup.sh PHONE_IP --check              after the reboot: what came up
# OTHER_PHONE_IP: another of your phones on the same GPU driver; its compiled-shader recipes are copied over, so that the
# first minutes are not spent compiling. Can be run again at any time. Build the GPU driver first (relish-gpu).
# FW       this phone's modem folder with slpi.* and venus.* (default as below)
# SENSORS  its sensor files: root/mnt/vendor/persist/sensors (from its own persist partition: debugfs -R "rdump /sensors DIR"
#          persist.img) and root/vendor/etc/sensors. Both are the phone's own files: never in a repository.
set -euo pipefail
[ $# -ge 1 ] || { sed -n 2,13p "$0"; exit 2; }
here=$(cd "$(dirname "$0")/.." && pwd); top=$(dirname "$here"); S=$top/ProjectRelish/scripts/ios
ip=$1
FW=${FW:-$top/../ios-sweet-latest/research/ios27.2/extras/fw/modem-all}
SENSORS=${SENSORS:-$here/backup/sensors/root}
p() { ssh -o LogLevel=ERROR -o ConnectTimeout=8 -o HostName="$ip" guac "$@"; }
step() { printf '\n== %s\n' "$*"; }
# iOS comes without sysctl, and which phone this is comes from it: put ours in first (the 7T Pro has it already)
have=$(p 'PATH=$PATH:/usr/sbin:/sbin:/usr/bin:/bin; for t in sysctl tar cksum install launchctl grep sed tr df chown; do command -v $t >/dev/null 2>&1 || printf "%s " $t; done; echo .' </dev/null) ||
	{ echo "phone not reached at $ip"; exit 1; }
if [ "${2:-}" != --check ]; then case " $have" in *" sysctl "*)
	step "the phone has no sysctl: installing it"; sh "$S/ksysctl-install.sh" "$ip" </dev/null || true ;;
esac; fi
have=$(printf '%s' "$have" | sed 's/sysctl //; s/\.$//')
[ -z "$have" ] || echo "NOTE: missing on the phone: $have"
b=$(p 'PATH=$PATH:/usr/sbin:/sbin; sysctl -n kern.sweet_board 2>/dev/null; true' </dev/null) || { echo "phone not reached at $ip"; exit 1; }
[ "$b" = guacamole ] || { echo "the phone at $ip says '${b:-nothing (a kernel before relish67?)}', not guacamole: stopping here"
	p 'uname -v; command -v sysctl; sysctl kern.ostype kern.bootargs' </dev/null || true; exit 1; }

if [ "${2:-}" = --check ]; then
	p 'uptime; sysctl kern.sweet_board
echo "== sensors"; n=$(grep -an "s since boot.*wland" /var/local/slpid.out | tail -1 | cut -d: -f1); tail -n +${n:-1} /var/local/slpid.out > /tmp/slpid.boot
grep -aE "^boot:|^daemon:|PD FAILURE|ERR-FATAL|smmu fault|calibration:" /tmp/slpid.boot | cut -c1-160 | head -45; grep -aE "sensors:|^motion:" /tmp/slpid.boot | tail -4 | cut -c1-220; grep -a "^raise:" /tmp/slpid.boot | tail -3
echo "config files read: $(grep -ac "^files:" /tmp/slpid.boot)"
echo "== Wi-Fi start"; L=$(grep -an "^wland up" /var/local/wland.out | tail -1 | cut -d: -f1); tail -n +${L:-1} /var/local/wland.out | grep -aE "our address|^up: \+|FW READY|\*\*\* joined|dhcp rx: ACK|\*\*\*.*fail" | cut -c1-120 | head -14
echo "== power votes"; sysctl kern.sweet_rpmh_diag | head -4 | cut -c1-200
echo "== sound"; tail -4 /var/local/adspd.out | cut -c1-160; sysctl kern.sweet_tb_user
echo "== video"; sysctl kern.sweet_venus_state kern.sweet_fb_video | cut -c1-1500
echo "== GPU"; echo "clients: $(tr "\n" " " < /var/local/relish-metal-clients)"; sysctl kern.sweet_gpu_stuck | head -1; sysctl kern.sweet_fb_refresh | cut -c1-200
grep -aE "refused|guard|panic" /var/local/relish-metal.log | tail -8 | cut -c1-220
echo "rotation: $(cd /var/local; ls -d *rotat* 2>/dev/null | tr "\n" " ")"
echo "== last boot"; sysctl -n kern.sweet_log_prev | grep -aE "panic|RECOVER|CrashDump" | tail -5 | cut -c1-200
echo "== crash reports today"; ls -t /var/mobile/Library/Logs/CrashReporter/*.ips /Library/Logs/CrashReporter/*.ips 2>/dev/null | sed "s#.*/##; s/-20[0-9-]*.*//" | head -60 | sort | uniq -c
df -h / | tail -1' </dev/null
	exit 0
fi
other=${2:-}
[ "$other" != "$ip" ] || { echo "both addresses are $ip: leave the second one out, or give the other phone's own"; exit 2; }
[ -f "$FW/slpi.mdt" ] && [ -f "$FW/venus.mdt" ] || { echo "no slpi.mdt / venus.mdt in $FW (set FW=)"; exit 1; }
[ -d "$SENSORS/mnt/vendor/persist/sensors/registry/registry" ] || { echo "no sensor files at $SENSORS (set SENSORS=)"; exit 1; }
G=$top/relish-gpu/out/m5-plugin-ios27/NativeAdrenoMetal.bundle
[ -f "$G/librelish_nmb.dylib" ] || { echo "no GPU driver at $G: build it first"; exit 1; }

step "sensor and video chip firmware, sensor files"
(cd "$FW" && COPYFILE_DISABLE=1 tar -cf - slpi.* $(ls slpir.jsn slpius.jsn 2>/dev/null)) | p 'mkdir -p /var/local/fw/modem-all && tar -C /var/local/fw/modem-all -xf - && chmod 644 /var/local/fw/modem-all/slpi*'
(cd "$FW" && COPYFILE_DISABLE=1 tar -cf - venus.*) | p 'D=/usr/standalone/firmware/sweet; mkdir -p $D && tar -C $D -xf - && chown 0:0 $D/venus.* && chmod 644 $D/venus.*'
(cd "$SENSORS" && COPYFILE_DISABLE=1 tar -cf - mnt vendor) | p 'mkdir -p /var/local/sensors && tar -C /var/local/sensors -xf - && chown -R 0:0 /var/local/sensors'
p 'ls /var/local/fw/modem-all/slpi.* | wc -l; ls -l /usr/standalone/firmware/sweet/venus.mdt; ls /var/local/sensors/mnt/vendor/persist/sensors/registry/registry | wc -l' </dev/null

step "the phone's sysctl (long values)"
sh "$S/ksysctl-install.sh" "$ip"
step "Wi-Fi, sound and sensor programs"
bash "$S/slpid-install.sh" "$ip"
step "the sensor program starts with the phone"
W=$(mktemp -d /tmp/guac-setup.XXXXXX); trap 'rm -rf "$W"' EXIT
L=/System/Library/xpc/launchd.plist
p "cat $L" </dev/null > "$W/in.plist"
if python3 -c "import plistlib,sys; sys.exit('/System/Library/LaunchDaemons/com.sweet.slpid.plist' not in plistlib.load(open(sys.argv[1],'rb'))['LaunchDaemons'])" "$W/in.plist"; then
	echo "already there"
else
	python3 "$S/launchd-add-job.py" "$W/in.plist" "$W/out.plist" slpid
	p "[ -f $L.pre-slpid ] || cp -p $L $L.pre-slpid; cp -p $L $L.new && cat > $L.new" < "$W/out.plist"
	[ "$(cksum < "$W/out.plist")" = "$(p "cksum < $L.new" </dev/null)" ] || { echo "launchd.plist did not arrive whole: not used"; exit 1; }
	p "mv $L.new $L; sync; ls -l $L" </dev/null
fi
step "24 MHz clock for sound"; bash "$S/tb24-install.sh" "$ip"
step "tap to wake"; bash "$S/tapwake.sh" "$ip"
step "hardware video"; sh "$S/vtvenus-build.sh"; sh "$S/vtvenus-install.sh" "$ip"

step "home screen (it resprings)"
bash "$S/sbkeep-install.sh" "$ip" || echo "(home screen part not confirmed: see the lines above)"

step "GPU driver"
if [ -n "$other" ]; then
	echo "shader recipes from $other"
	D=/var/local/relish-shader-cache
	p "install -d -m 1777 $D $D/m2v $D/nir $D/air-recipes $D/air-recipes/bc" </dev/null
	ssh -o LogLevel=ERROR -o ConnectTimeout=8 -o HostName="$other" guac "cd $D && tar -cf - m2v air-recipes" </dev/null | p "tar -C $D -xf -; chmod 1777 $D/m2v $D/air-recipes $D/air-recipes/bc; du -sh $D" ||
		echo "(not copied: the shaders compile on first use instead)"
fi
p "printf '*\n' > /var/local/relish-metal-clients; chmod 644 /var/local/relish-metal-clients" </dev/null
# landscape: the Metal plug-in turns the rotated framebuffer into the portrait panel only while the first file is there; the second
# is the direction (as on the 7T Pro). Read when a process starts. Roots from before 2026-12-08 do not have them.
p 'touch /var/local/NativeAdrenoMetal.rotation /var/local/sweet-rotate-ccw; ls /var/local/NativeAdrenoMetal.rotation /var/local/sweet-rotate-ccw' </dev/null
sh "$top/relish-gpu/tools/m5/install-plugin-ios.sh" "$ip"
printf '\nALL INSTALLED. Now reboot the phone.\n'
