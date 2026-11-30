#!/bin/sh
# shellcheck disable=SC2086  # The shell splits ${wait} and ${packages} into words on purpose.
# Runs in an installed system, as root, for scripts/upgrade-test.sh, whose web
# server serves it: reports the state of Alnilam's packages and of their
# repository on the terminal and on the serial port, where the test reads it.
# Argument: the step, before (refresh the package lists), upgrade (refresh
# them, then install what the repository updated) or rebooted (report only).
step="$1"
packages="alnilam-base alnilam-artwork alnilam-archive-keyring"
# Plasma's update notifier may hold APT's locks while PackageKit refreshes the
# package lists. apt-get waits for dpkg's lock when given this option.
wait="-o DPkg::Lock::Timeout=600"

# Refreshes the package lists. The option above does not cover the lock on the
# lists, and apt-get update gives up at once when another process holds it, so
# it is tried again, every ten seconds for up to ten minutes, while the lock
# is held.
update() {
	tries=0
	while :; do
		apt-get update > /var/tmp/apt-update.log 2>&1
		status=$?
		cat /var/tmp/apt-update.log
		if [ "${status}" -eq 0 ] || [ "${tries}" -ge 60 ] ||
			! grep -q '^E: Could not get lock /var/lib/apt/lists/lock' /var/tmp/apt-update.log; then
			break
		fi
		tries=$((tries + 1))
		sleep 10
	done
	echo "APT-UPDATE-EXIT ${status}"
}

report() {
	echo "STEP ${step} BEGIN"
	case "${step}" in
		before)
			update
			;;
		upgrade)
			update
			apt-get --simulate upgrade | grep '^Inst alnilam'
			DEBIAN_FRONTEND=noninteractive apt-get ${wait} install --yes --only-upgrade ${packages}
			echo "APT-INSTALL-EXIT $?"
			;;
		rebooted) ;;
		*) echo "Unknown step: ${step}" ;;
	esac
	dpkg-query --show --showformat='VERSION ${Package} ${Version}\n' ${packages}
	apt-cache policy alnilam-base
	dpkg-divert --list | grep -E 'os-release|plymouthd.defaults'
	grep -H '^NAME=' /usr/lib/os-release /etc/os-release
	echo "STEP ${step} END"
}

report 2>&1 | tee /dev/ttyS0
