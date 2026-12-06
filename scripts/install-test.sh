#!/bin/bash
# Installs the live image on an empty virtual disk with Calamares, then boots
# the installed system and checks it, then reinstalls GRUB as an upgrade of
# GRUB does and boots once more. Every step is photographed into
# /out/install/<firmware>-<date>/. Runs inside the tester container, where /src
# is the repository and /out holds the image. Arguments: the firmware (bios,
# uefi or secureboot), and the software groups to choose, among science,
# engineering, developer, gaming and morocco (none by default); with the
# network, the test fails if the first two packages of a chosen group are
# missing from the installed system. With NETWORK=off in the environment, the
# machine has no network at all, and the screenshots go to
# /out/install/<firmware>-offline-<date>/. The installer's
# encryption box is ticked by default, and the test types the passphrase on
# the Partitions page and at GRUB's prompt on every boot; ENCRYPT=off unticks
# it, and the screenshots then go to /out/install/<firmware>-unencrypted-<date>/.
#
# The installer is driven with the keyboard and the mouse, at positions
# measured on its pages at the live desktop's size, 1280 by 800. The guest
# reports the end of the installation itself: a watcher started in the live
# session writes INSTALLED to the serial port once the installer has mounted
# its target and unmounted it again.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
firmware="${1:-uefi}"
shift || true
groups=("$@")
# The first two packages of each chosen group, which the checks look for on
# the installed system.
group_packages=()
for group in "${groups[@]}"; do
	mapfile -t found < <(awk -v id="${group}" '
		$1 == "-" && $2 == "id:" { inside = ($3 == id); listing = 0; next }
		inside && /^ +packages:/ { listing = 1; next }
		listing && /^ +- / { print $2; if (++n == 2) exit; next }
		listing { exit }
	' "/src/packages/calamares-settings-${DISTRO_ID}/calamares/modules/packagechooser.conf")
	if [ "${#found[@]}" -eq 0 ]; then
		echo "Unknown software group: ${group} (use science, engineering, developer, gaming or morocco)" >&2
		exit 2
	fi
	group_packages+=("${found[@]}")
done
# The packages that installed systems keep from the live image.
kept_packages="$(sed -n 's/^kept="\(.*\)"$/\1/p' /src/live/config/hooks/normal/9010-kept-packages.hook.chroot)"
network="${NETWORK:-on}"
case "${network}" in
	on) suffix="" ;;
	off) suffix="-offline" ;;
	*) echo "NETWORK must be on or off, not ${network}" >&2; exit 2 ;;
esac
encrypt="${ENCRYPT:-on}"
case "${encrypt}" in
	on) ;;
	off) suffix="${suffix}-unencrypted" ;;
	*) echo "ENCRYPT must be on or off, not ${encrypt}" >&2; exit 2 ;;
esac
image="/out/${DISTRO_ID}-${DISTRO_VERSION}-amd64.hybrid.iso"
if [ ! -f "${image}" ]; then
	echo "No image at ${image}: run make iso first" >&2
	exit 1
fi
dir="/out/install/${firmware}${suffix}-$(date +%Y%m%d-%H%M%S)"
mkdir -p "${dir}"
# The upgrade test reads this mark, to type the passphrase when it boots the
# installed system.
if [ "${encrypt}" = on ]; then
	touch "${dir}/encrypted"
fi
disk="${dir}/disk.raw"
truncate -s 40G "${disk}"
serial="${dir}/serial.log"
password="alnilam-test"
step=0

# shellcheck source=scripts/vm-lib.sh
. /src/scripts/vm-lib.sh

# Saves a numbered screenshot: snap <name>.
snap() {
	step=$((step + 1))
	shot "${dir}/$(printf '%02d' "${step}")-$1.png"
}

# Starts QEMU in the background, from the live image or from the disk.
start() {
	qemu_args=(-cpu max -smp 4 -m 4096 -display none
		-device qemu-xhci -device usb-tablet -parallel none
		-serial "file:${serial}"
		-drive "file=${disk},format=raw,if=virtio"
		-monitor "unix:${monitor_socket},server,nowait"
		-qmp "unix:${qmp_socket},server,nowait")
	firmware_options "${firmware}" "${dir}/vars.fd"
	if [ "$1" = live ]; then
		qemu_args+=(-cdrom "${image}" -boot d)
	fi
	if [ "${network}" = off ]; then
		qemu_args+=(-nic none)
	fi
	qemu-system-x86_64 -machine "${machine}" "${qemu_args[@]}" &
	qemu=$!
	sleep 2
}

# Stops QEMU and waits for it to exit.
stop() {
	monitor quit || true
	wait "${qemu}" || true
}

# Opens a terminal in the guest's Plasma session.
terminal() {
	press ctrl alt t
	sleep 40
}

echo "Installation test: ${firmware} firmware, network ${network}, groups: ${groups[*]:-none}, in ${dir}"

# --- Phase 1: install from the live image -----------------------------------

start live
# The boot menu starts the live system by itself after ten seconds.
sleep 8
snap live-menu
sleep 404
# A session starts with the pointer in the middle of the screen, where the
# Welcome Center's button or picture shows a tooltip over the page: the
# pointer moves to the empty desktop on the right half a minute before each
# photograph, since the emulated Welcome Center took between 3 and 15 seconds
# to take the tooltip away.
point 1220 400
sleep 30
snap live-desktop

# The watcher, then the installer, from the same terminal.
terminal
type_text "sudo sh -c 'until grep -q calamares-root /proc/mounts; do sleep 5; done; while grep -q calamares-root /proc/mounts; do sleep 5; done; echo INSTALLED > /dev/ttyS0' &"
press ret
sleep 3
type_text "calamares-install-${DISTRO_ID}"
press ret
sleep 120
snap welcome
click 1008 677
sleep 10
snap location
click 1008 677
sleep 10
snap keyboard
click 1008 677
sleep 12
click 334 186
sleep 10
# The encryption box starts ticked: the passphrase goes into its two fields,
# or a click on the box unticks it.
if [ "${encrypt}" = on ]; then
	click 553 491
	type_text "${password}"
	click 779 491
	type_text "${password}"
else
	click 335 491
fi
sleep 4
snap partitions
click 1008 677
sleep 10

# A test user, named after nothing real.
type_text "Test User"
click 427 346
type_text "${password}"
click 633 346
type_text "${password}"
sleep 4
snap users
click 1008 677
sleep 10

# The software page: the first group by a click, the others by Ctrl+click.
declare -A row=([science]=151 [engineering]=168 [developer]=185 [gaming]=202 [morocco]=219)
first=1
for group in "${groups[@]}"; do
	if [ "${first}" = 1 ]; then
		click 400 "${row[${group}]}"
		first=0
	else
		click_with ctrl 400 "${row[${group}]}"
	fi
	sleep 3
done
sleep 3
snap software
click 1008 677
sleep 10
snap summary
click 1008 736
started=${SECONDS}

# Wait for the guest's signal, pressing Shift every two minutes so that the
# screen stays on, with a screenshot every ten minutes.
until grep -q INSTALLED "${serial}" 2> /dev/null; do
	sleep 120
	press shift
	if (((SECONDS - started) % 600 < 120)); then
		snap installing
	fi
	if ((SECONDS - started > 4 * 3600)); then
		echo "The installation did not finish within four hours" >&2
		snap timeout
		stop
		exit 1
	fi
done
echo "Installed in $(((SECONDS - started) / 60)) minutes"
sleep 10
snap finished
stop

# --- Phase 2: boot the installed system and check it --------------------------

# Checks the installed system from a terminal, in two screens. The EFI
# partition is readable by root only (Calamares mounts it with umask=0077), so
# sudo is authenticated first; it then stays authenticated for some minutes.
check_installed() {
	type_text "sudo -v"
	press ret
	sleep 8
	type_text "${password}"
	press ret
	sleep 5
	type_text "clear; hostname; head -2 /etc/os-release; grep DISTRIBUTOR /etc/default/grub; sudo ls /boot/efi/EFI /boot/efi/EFI/${DISTRO_ID}; sudo cat /boot/efi/EFI/debian/grub.cfg; sudo efibootmgr | head -5"
	press ret
	sleep 20
	snap "$1-system"
	type_text "clear; od -An -tu1 /sys/firmware/efi/efivars/SecureBoot-*; dpkg -l live-boot calamares-settings-${DISTRO_ID} ${group_packages[*]} ${kept_packages} | tail -n +6; ls /etc/live /etc/xdg/kscreenlockerrc /etc/xdg/plasma-welcomerc"
	press ret
	sleep 20
	snap "$1-packages"
	# With the network, the chosen groups' packages must be installed. The
	# installer skips them without stopping when its internet check fails
	# (skip_if_no_internet), and a photograph shows that only to whoever reads
	# it, so the guest also reports each package to the serial port.
	if [ "${network}" = on ] && [ "${#group_packages[@]}" -gt 0 ]; then
		type_text "(echo; for p in ${group_packages[*]}; do if dpkg -s \$p 2> /dev/null | grep -q 'Status: install ok installed'; then echo $1-ok \$p.; else echo $1-missing \$p.; fi; done) | sudo tee /dev/ttyS0 > /dev/null"
		press ret
		sleep 30
		local p
		for p in "${group_packages[@]}"; do
			if ! grep -q -F "$1-ok ${p}." "${serial}"; then
				missing+=("${p} ($1 boot)")
			fi
		done
	fi
}
missing=()

# Photographs the first seconds of a boot, where GRUB shows its menu. On an
# encrypted disk the menu waits for the disk's key, so the photographs last
# longer.
boot_screens() {
	local i count=10
	if [ "${encrypt}" = on ]; then
		count=20
	fi
	for i in $(seq 1 "${count}"); do
		sleep 3
		snap "$1-boot"
	done
}

# Unlocks an encrypted disk at GRUB's prompt, which comes before its menu, a
# given number of seconds after the machine starts; the system then unlocks
# itself with the key file that the installer put in its initramfs:
# unlock <name of the boot> <seconds>.
unlock() {
	if [ "${encrypt}" = on ]; then
		sleep "$2"
		snap "$1-passphrase"
		type_text "${password}"
		press ret
	fi
}

start disk
unlock first 40
boot_screens first
sleep 300
snap login
type_text "${password}"
press ret
sleep 150
point 1220 400
sleep 30
snap desktop
terminal
check_installed first

# --- Phase 3: reinstall GRUB as its upgrades do, then boot again ------------

case "${firmware}" in
	bios) grub="grub-pc" ;;
	*) grub="grub-efi-amd64" ;;
esac
# sudo is still authenticated from the checks.
type_text "clear; sudo DEBIAN_FRONTEND=noninteractive dpkg-reconfigure ${grub}"
press ret
sleep 240
snap grub-reinstalled
type_text "sudo reboot"
press ret
unlock second 120
boot_screens second
sleep 300
snap login-again
type_text "${password}"
press ret
sleep 180
terminal
check_installed second
stop
echo "Screenshots in ${dir}"
if [ "${#missing[@]}" -gt 0 ]; then
	echo "Chosen but not installed: ${missing[*]}" >&2
	exit 1
fi
