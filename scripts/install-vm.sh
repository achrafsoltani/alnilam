#!/bin/bash
# Boots a machine with a disk of its own, for installation tests: with the
# live image in its drive (argument "live"), to install, or without it ("disk"),
# to start the installed system. The disk and the firmware's variables, boot
# entries included, are kept in /out/install/<firmware>/ from one boot to the
# next. Runs inside the tester container, in the foreground; vm-ctl.sh drives
# the machine from outside. Arguments: the firmware (bios, uefi or secureboot)
# and live or disk.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
firmware="${1:-uefi}"
medium="${2:-live}"
image="/out/${DISTRO_ID}-${DISTRO_VERSION}-amd64.hybrid.iso"
dir="/out/install/${firmware}"
mkdir -p "${dir}"
# A sparse file: it takes only the space the installation writes.
disk="${dir}/disk.raw"
[ -f "${disk}" ] || truncate -s 40G "${disk}"

# shellcheck source=scripts/vm-lib.sh
. /src/scripts/vm-lib.sh
qemu_args=(-cpu max -smp 4 -m 4096 -display none
	-device qemu-xhci -device usb-tablet -parallel none
	-serial "file:${dir}/serial.log"
	-drive "file=${disk},format=raw,if=virtio"
	-monitor "unix:${monitor_socket},server,nowait"
	-qmp "unix:${qmp_socket},server,nowait")
firmware_options "${firmware}" "${dir}/vars.fd"
case "${medium}" in
	live) qemu_args+=(-cdrom "${image}" -boot d) ;;
	disk) ;;
	*) echo "Unknown medium: ${medium} (use live or disk)" >&2; exit 2 ;;
esac

echo "Booting with ${firmware} firmware, ${accel} acceleration, from the ${medium} medium"
exec qemu-system-x86_64 -machine "${machine}" "${qemu_args[@]}"
