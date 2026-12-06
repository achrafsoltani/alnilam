#!/bin/bash
# Tests that an installed system receives updates of Alnilam's packages from
# the project's package repository. It boots a system that
# scripts/install-test.sh installed from an image built with the test
# repository (make iso REPO_URL=http://10.0.2.2:8000/
# REPO_KEY=build/test-key/alnilam-archive-keyring.pgp), on a copy-on-write
# overlay that leaves the installed disk as it is, and serves it the
# repository at that address, where QEMU's user network shows the host. The
# system first refreshes its package lists from the repository as the image
# has it; the repository then publishes a later version of every package,
# which the system installs; and the system boots again. In the guest,
# scripts/upgrade-check.sh reports each step on the serial port, where this
# script checks it. Runs inside the tester container, where /src is the
# repository, with the repository's two states from scripts/upgrade-repos.sh
# in /src/build/upgrade-test, and /out holds the installed systems. Argument:
# a folder of out/install/, by default the latest one. Exits with an error if
# any check fails.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
states=/src/build/upgrade-test
if [ ! -f "${states}/after/dists/${DEBIAN_SUITE}/InRelease" ]; then
	echo "No repository states in build/upgrade-test: make upgrade-test prepares them" >&2
	exit 1
fi
if [ -n "${1:-}" ]; then
	installed="/out/install/$(basename "$1")"
else
	installed="$(find /out/install -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' 2> /dev/null |
		sort -n | tail -n 1 | cut -d ' ' -f 2-)"
fi
if [ ! -f "${installed}/disk.raw" ]; then
	echo "No installed system in ${installed:-/out/install}: run make install-test first" >&2
	exit 1
fi
name="$(basename "${installed}")"
firmware="${name%%-*}"
dir="/out/upgrade/${name}-$(date +%Y%m%d-%H%M%S)"
mkdir -p "${dir}"
serial="${dir}/serial.log"
password="alnilam-test"
step=0
failures=0

# shellcheck source=scripts/vm-lib.sh
. /src/scripts/vm-lib.sh

# Saves a numbered screenshot: snap <name>.
snap() {
	step=$((step + 1))
	shot "${dir}/$(printf '%02d' "${step}")-$1.png"
}

# The machine writes to an overlay, and to a copy of the firmware's variables.
qemu-img create -q -f qcow2 -b "${installed}/disk.raw" -F raw "${dir}/overlay.qcow2"
if [ -f "${installed}/vars.fd" ]; then
	cp "${installed}/vars.fd" "${dir}/vars.fd"
fi

# The web server's folder holds one state of the repository and the guest's
# check script. The server works in that folder from its start, so the folder
# is emptied and filled again, never replaced.
www=/tmp/www
mkdir -p "${www}"
serve() {
	find "${www}" -mindepth 1 -delete
	cp -a "${states}/$1/." "${www}/"
	cp /src/scripts/upgrade-check.sh "${www}/"
}
serve before
busybox httpd -f -p 8000 -h "${www}" &
httpd=$!

start() {
	qemu_args=(-cpu max -smp 4 -m 4096 -display none
		-device qemu-xhci -device usb-tablet -parallel none
		-serial "file:${serial}"
		-drive "file=${dir}/overlay.qcow2,format=qcow2,if=virtio"
		-monitor "unix:${monitor_socket},server,nowait"
		-qmp "unix:${qmp_socket},server,nowait")
	firmware_options "${firmware}" "${dir}/vars.fd"
	qemu-system-x86_64 -machine "${machine}" "${qemu_args[@]}" &
	qemu=$!
	sleep 2
}

stop() {
	monitor quit || true
	wait "${qemu}" || true
	kill "${httpd}" 2> /dev/null || true
}

# Unlocks the disk at GRUB's prompt, a given number of seconds after the
# machine starts, when the installation test encrypted it, which it marks in
# the installation's folder: unlock <name of the boot> <seconds>.
unlock() {
	if [ -e "${installed}/encrypted" ]; then
		sleep "$2"
		snap "$1-passphrase"
		type_text "${password}"
		press ret
	fi
}

# Logs in once the system has booted and opens a terminal: log_in <name of the
# boot, for the screenshots>.
log_in() {
	sleep 330
	snap "$1-login"
	type_text "${password}"
	press ret
	sleep 180
	snap "$1-desktop"
	press ctrl alt t
	sleep 40
}

# Runs a command as root through sudo, answering its password prompt. sudo -k
# makes sudo ask every time, so that the typed password never meets a sudo
# that stopped asking, nor a sudo whose grace period ran out during a long
# step: as_root <command>.
as_root() {
	type_text "clear; sudo -k; sudo $1"
	press ret
	sleep 8
	type_text "${password}"
	press ret
}

# Waits for a line on the serial port, pressing Shift every two minutes so
# that the screen does not lock: wait_for <line> <minutes>.
wait_for() {
	local limit=$((SECONDS + $2 * 60))
	until tr -d '\r' < "${serial}" 2> /dev/null | grep -qx "$1"; do
		if ((SECONDS > limit)); then
			echo "No \"$1\" on the serial port within $2 minutes" >&2
			snap timeout
			return 1
		fi
		sleep 120
		press shift
	done
}

echo "Upgrade test: ${name}, ${firmware} firmware, in ${dir}"
start
unlock first 40
log_in first
# The check script comes from the test's web server, like the repository.
type_text "/usr/lib/apt/apt-helper download-file http://10.0.2.2:8000/upgrade-check.sh /var/tmp/upgrade-check.sh"
press ret
sleep 15
as_root "sh /var/tmp/upgrade-check.sh before"
wait_for "STEP before END" 30 || { stop; exit 1; }
snap before

# The repository publishes the later version.
serve after
as_root "sh /var/tmp/upgrade-check.sh upgrade"
wait_for "STEP upgrade END" 60 || { stop; exit 1; }
snap upgraded

as_root reboot
unlock second 120
log_in second
as_root "sh /var/tmp/upgrade-check.sh rebooted"
wait_for "STEP rebooted END" 30 || { stop; exit 1; }
snap rebooted
stop

# --- The checks, on what the guest reported ----------------------------------

# Prints one step's report: section <step>.
section() {
	tr -d '\r' < "${serial}" | sed -n "/^STEP $1 BEGIN\$/,/^STEP $1 END\$/p"
}
# Checks that a step's report has, or lacks, a line matching an extended
# regular expression: has <step> <description> <regex>, and lacks likewise.
has() {
	if section "$1" | grep -Eq -- "$3"; then
		echo "PASS  $2"
	else
		echo "FAIL  $2"
		failures=$((failures + 1))
	fi
}
lacks() {
	if section "$1" | grep -Eq -- "$3"; then
		echo "FAIL  $2"
		failures=$((failures + 1))
	else
		echo "PASS  $2"
	fi
}

url='http://10\.0\.2\.2:8000'
version="${DISTRO_VERSION//./\\.}"
packages=("${DISTRO_ID}-base" "${DISTRO_ID}-artwork" "${DISTRO_ID}-archive-keyring")
has before "the system fetched the repository's signed index" "^(Get|Hit):[0-9]+ ${url} ${DEBIAN_SUITE} InRelease"
lacks before "apt reported no error or warning about the repository" "^(W|E|Err):.*10\\.0\\.2\\.2"
has before "apt-get update succeeded" '^APT-UPDATE-EXIT 0$'
has before "apt takes ${DISTRO_ID}-base from the repository" "500 ${url} ${DEBIAN_SUITE}/main amd64 Packages"
for package in "${packages[@]}"; do
	has before "${package} is at the image's version, ${DISTRO_VERSION}" "^VERSION ${package} ${version}\$"
done
lacks upgrade "apt reported no error or warning about the updated repository" "^(W|E|Err):.*10\\.0\\.2\\.2"
has upgrade "apt upgrade would install the repository's later ${DISTRO_ID}-base" "^Inst ${DISTRO_ID}-base \\[${version}\\] \\(${version}\\+test1 "
has upgrade "the upgrade succeeded" '^APT-INSTALL-EXIT 0$'
for package in "${packages[@]}"; do
	has upgrade "${package} is now at ${DISTRO_VERSION}+test1" "^VERSION ${package} ${version}\\+test1\$"
done
for report in upgrade rebooted; do
	has "${report}" "os-release is still diverted by ${DISTRO_ID}-base (${report})" "^diversion of /usr/lib/os-release to /usr/lib/os-release\\.debian by ${DISTRO_ID}-base\$"
	has "${report}" "Plymouth's defaults are still diverted by ${DISTRO_ID}-artwork (${report})" "^diversion of /usr/share/plymouth/plymouthd\\.defaults to /usr/share/plymouth/plymouthd\\.defaults\\.debian by ${DISTRO_ID}-artwork\$"
	has "${report}" "the system is still named ${DISTRO_FULL_NAME} (${report})" "^/usr/lib/os-release:NAME=\"${DISTRO_FULL_NAME}\"\$"
done
has rebooted "the upgraded system booted again, with ${DISTRO_ID}-base ${DISTRO_VERSION}+test1" "^VERSION ${DISTRO_ID}-base ${version}\\+test1\$"

echo "Screenshots and the serial log in ${dir}"
if [ "${failures}" -gt 0 ]; then
	echo "${failures} check(s) failed"
	exit 1
fi
echo "All checks passed"
