#!/bin/bash
# Drives a machine started by install-vm.sh, from inside its container:
#   vm-ctl.sh shot <file>            save the screen as a PNG file
#   vm-ctl.sh press <key>...         press a chord of QEMU key codes
#   vm-ctl.sh type <text>            type text on a US layout
#   vm-ctl.sh click <x> <y>          click at a point of a 1280x800 screen
#   vm-ctl.sh click-with <key> <x> <y>  click with a modifier key held
#   vm-ctl.sh monitor <command>      send a command to QEMU's monitor
set -euo pipefail

# shellcheck source=scripts/vm-lib.sh
. /src/scripts/vm-lib.sh
command="$1"
shift
case "${command}" in
	shot) shot "$1" ;;
	press) press "$@" ;;
	type) type_text "$1" ;;
	click) click "$@" ;;
	click-with) click_with "$@" ;;
	monitor) monitor "$1" ;;
	*) echo "Unknown command: ${command}" >&2; exit 2 ;;
esac
