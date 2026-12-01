#!/bin/bash
# Boots the live image in QEMU and saves a screenshot of its boot menu, then one
# every 30 seconds, to check that the live desktop starts. It then opens a
# terminal in the guest and shows how the guest booted (whether through UEFI,
# the kernel's lockdown state, and the firmware's Secure Boot variable), then
# the system's identity, then the global theme in use and the settings of the
# panel's launcher, then KDE's About this System page, then the bare desktop,
# then the text console of the third virtual terminal, and on it the
# protections in force.
# Runs inside the tester container, where /src is the repository and /out
# holds the image.
# Arguments: the firmware (bios, uefi or secureboot) and the number of minutes
# of screenshots before the terminal checks.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
firmware="${1:-bios}"
minutes="${2:-10}"
image="/out/${DISTRO_ID}-${DISTRO_VERSION}-amd64.hybrid.iso"
if [ ! -f "${image}" ]; then
	echo "No image at ${image}: run make iso first" >&2
	exit 1
fi
shots="/out/screens/${firmware}-$(date +%Y%m%d-%H%M%S)"
mkdir -p "${shots}"

# shellcheck source=scripts/vm-lib.sh
. /src/scripts/vm-lib.sh
qemu_args=(-cpu max -smp 4 -m 4096 -cdrom "${image}" -boot d -display none
	-monitor "unix:${monitor_socket},server,nowait"
	-qmp "unix:${qmp_socket},server,nowait")
firmware_options "${firmware}" /tmp/vars.fd

echo "Booting ${image} with ${firmware} firmware and ${accel} acceleration"
qemu-system-x86_64 -machine "${machine}" "${qemu_args[@]}" &
qemu=$!

# Photograph the boot menu while it counts down: it starts its default entry,
# the live system, by itself after ten seconds. Under emulation the menu
# appears within 2 seconds on BIOS and after about 6 on UEFI.
sleep 8
monitor "screendump ${shots}/menu.png -f png"

for ((i = 1; i <= minutes * 2; i++)); do
	sleep 30
	monitor "screendump ${shots}/$(printf '%04d' $((8 + i * 30)))s.png -f png"
done

# Open a terminal with Plasma's shortcut and show how the guest booted:
# /sys/firmware/efi exists only under UEFI; the kernel's lockdown state comes
# from securityfs; and the firmware's SecureBoot variable, when the firmware
# has one, ends in 1 when Secure Boot is on.
press ctrl alt t
sleep 45
type_text "ls -d /sys/firmware/efi; cat /sys/kernel/security/lockdown; od -An -tu1 /sys/firmware/efi/efivars/SecureBoot-*"
press ret
sleep 15
monitor "screendump ${shots}/terminal.png -f png"

# The system's identity: its host name, the live user's full name, its
# os-release, and the dpkg vendor.
type_text "clear; hostname; getent passwd user; cat /etc/os-release; readlink /etc/dpkg/origins/default"
press ret
sleep 15
monitor "screendump ${shots}/identity.png -f png"

# The global theme that Plasma's startup applied for the live user, the
# configuration folders it read the choice from, and the settings of the
# panel's launcher, where the theme's setup script writes the button's icon.
type_text "clear; echo \$XDG_CONFIG_DIRS; cat \$HOME/.config/kdedefaults/package; echo; grep -e plugin=org.kde.plasma.kickoff -e icon= \$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
press ret
sleep 15
monitor "screendump ${shots}/launcher.png -f png"

# KDE's About this System page, which reads os-release and kcm-about-distrorc.
type_text "kinfocenter"
press ret
sleep 75
monitor "screendump ${shots}/about.png -f png"

# Then the bare desktop and its wallpaper, with Plasma's Peek at Desktop
# shortcut, which minimises every window.
press meta_l d
sleep 15
monitor "screendump ${shots}/desktop.png -f png"

# Last, the text console of the third virtual terminal, where the live user
# is logged in by itself: the greeting above the login comes from /etc/issue,
# and the notice after it from /etc/motd.
press ctrl alt f3
sleep 20
monitor "screendump ${shots}/console.png -f png"

# On that console, the protections in force on the running system: the
# kernel's settings that alnilam-base adds, the firewall's state and rules,
# and Flatpak's remotes.
type_text "clear; grep . /proc/sys/kernel/yama/ptrace_scope /proc/sys/kernel/kptr_restrict /proc/sys/kernel/kexec_load_disabled /proc/sys/dev/tty/ldisc_autoload /proc/sys/net/ipv4/conf/all/accept_redirects /proc/sys/net/ipv4/conf/all/send_redirects; systemctl is-active ufw; sudo ufw status; flatpak remotes"
press ret
sleep 20
monitor "screendump ${shots}/security.png -f png"

kill "${qemu}"
echo "Screenshots in ${shots}"
