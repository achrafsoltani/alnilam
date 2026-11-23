#!/bin/bash
# Boots the live image in a QEMU window for interactive use. Runs inside the
# tester container, which receives the host's X display. Argument: the firmware
# (bios, uefi or secureboot).
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
firmware="${1:-uefi}"
image="/out/${DISTRO_ID}-${DISTRO_VERSION}-amd64.hybrid.iso"
if [ ! -f "${image}" ]; then
	echo "No image at ${image}: run make iso first" >&2
	exit 1
fi

# A USB tablet lets the mouse move in and out of the window without being
# captured. Without a serial or parallel port, the window's View menu offers no
# console other than the machine's screen; those consoles show nothing but
# black. The monitor socket lets the host look at the screen and send keys
# with "podman exec" while the window is open.
# shellcheck source=scripts/vm-lib.sh
. /src/scripts/vm-lib.sh
qemu_args=(-name "${DISTRO_NAME} ${DISTRO_VERSION} (${firmware})" -cpu max -smp 4 -m 4096
	-cdrom "${image}" -boot d -display gtk -device qemu-xhci -device usb-tablet
	-serial none -parallel none -monitor "unix:${monitor_socket},server,nowait"
	-qmp "unix:${qmp_socket},server,nowait")
firmware_options "${firmware}" /tmp/vars.fd

echo "Opening ${image} with ${firmware} firmware and ${accel} acceleration"
exec qemu-system-x86_64 -machine "${machine}" "${qemu_args[@]}"
