# relish-device-guacamole

OnePlus 7 Pro (`guacamole`, SM8150 / Snapdragon 855) for [Project Relish](https://github.com/project-relish/ProjectRelish).

What works: [status page](https://github.com/project-relish/ProjectRelish/blob/main/devices/guacamole/STATUS.md). Relish's own
kernel boots iOS on it since 2026-12-24 (relish67).

- `ios/boot-args.txt`: the iOS boot arguments.
- `ios/guacamole-setup.sh PHONE_IP`: puts Relish's programs, sensor files, hardware video and GPU driver on a phone that
  runs Relish's kernel; `--check` after the reboot shows what came up.
- `macos/boot-args.txt`: the macOS boot arguments (kext lists: relish-device-hotdogg's).
- `ios/guacamole-mkroot.sh`: builds the iOS root for the partition `ios27`.
- `docs/guacamole.md`: board notes. `docs/dualboot.md`: partitions and the boot menu. `docs/ios27.md`: iOS notes up to
  November 2026.

## How it differs from the 7T Pro 5G McLaren (hotdogg)

| | guacamole | hotdogg |
|---|---|---|
| Memory | 8 GB: 5 GB for the OS, 2 GB for the GPU (6 and 12 GB: `build.sh -ram`, not tested) | 12 GB: 8 + 3 |
| iOS and macOS roots | HFS+ on their own partitions, `ios27` and `macos` (APFS not tested) | APFS in a file on `userdata` |
| Android from the menu | the menu loads `boot_a` itself: Android must be in slot A | restart into `recovery_b` |
| Video decoder / sensor processor memory | 0x97200000 / 0x97700000 | 0x90e00000 / 0x91300000 |
| Modem | in the chip | external 5G modem on PCIe |
| GPU top speed | 585 MHz | 675 MHz |

The kernel and the programs tell the phones apart by the device tree's `/sweet-board` (none = guacamole;
`sysctl kern.sweet_board`).

## Building the boot image

In ProjectRelish: `local.conf`, plus `local.guacamole.conf` for this phone's own `STOCK_BOOT`, `SHIM_IMAGE` (relish-shim,
`BOARD=guacamole`), `RELISH_RESEARCH` (GPU firmware in `gpu/fw/`, or where `mkwlanfw.sh` puts it) and `RELISH_DTB` (`haptics/`). Then
`./build.sh -device guacamole -os iOS,macOS,Android -bootonly`.
