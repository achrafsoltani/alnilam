#!/bin/bash
# shellcheck disable=SC2034,SC2054  # Callers use the variables set here; QEMU's options contain commas.
# Functions shared by the scripts that run the image in QEMU: the firmware
# options, and the helpers that look at a running machine and type or click
# into it through QEMU's monitor and QMP sockets. Sourced, not run.

monitor_socket=/tmp/monitor.sock
qmp_socket=/tmp/qmp.sock

# Sets accel and machine, and appends the firmware's options to qemu_args:
# firmware_options <bios|uefi|secureboot> <file for the firmware's variables>
# The variables file holds the firmware's settings, its boot entries among
# them; it is made from the firmware's template only when it does not exist,
# so that an installed system's boot entry survives from one boot to the next.
firmware_options() {
	local firmware="$1" vars="$2"
	# Hardware acceleration when the host offers it, software emulation otherwise.
	accel=tcg
	if [ -w /dev/kvm ]; then
		accel=kvm
	fi
	machine="q35,accel=${accel}"
	case "${firmware}" in
		bios)
			;;
		uefi)
			[ -f "${vars}" ] || cp /usr/share/OVMF/OVMF_VARS_4M.fd "${vars}"
			qemu_args+=(-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
				-drive "if=pflash,format=raw,file=${vars}")
			;;
		secureboot)
			# Firmware with Secure Boot enforced and Microsoft's keys enrolled.
			machine="${machine},smm=on"
			[ -f "${vars}" ] || cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd "${vars}"
			qemu_args+=(-global driver=cfi.pflash01,property=secure,value=on
				-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd
				-drive "if=pflash,format=raw,file=${vars}")
			;;
		*)
			echo "Unknown firmware: ${firmware} (use bios, uefi or secureboot)" >&2
			return 2
			;;
	esac
}

# Sends one command to QEMU's human monitor.
monitor() {
	echo "$1" | socat - "UNIX-CONNECT:${monitor_socket}" > /dev/null
}

# Sends one QMP command, after the capabilities handshake that QMP requires on
# every new connection.
qmp() {
	printf '%s\n%s\n' '{"execute": "qmp_capabilities"}' "$1" |
		socat - "UNIX-CONNECT:${qmp_socket}" > /dev/null
}

# Saves the machine's screen as a PNG file: shot <file>.
shot() {
	monitor "screendump $1 -f png"
}

# Presses and releases a chord of keys, given as QEMU key codes with the
# modifiers first, in one QMP command. The guest then receives each press with
# its release and never sees a key held down. The monitor's sendkey sends them
# apart, and whenever the emulated machine stalled between the two, the guest's
# auto-repeat garbled the typed command ("locccccccccckdown").
press() {
	local events="" code i
	for code in "$@"; do
		events+="{\"type\": \"key\", \"data\": {\"down\": true, \"key\": {\"type\": \"qcode\", \"data\": \"${code}\"}}},"
	done
	for ((i = $#; i >= 1; i--)); do
		events+="{\"type\": \"key\", \"data\": {\"down\": false, \"key\": {\"type\": \"qcode\", \"data\": \"${!i}\"}}},"
	done
	qmp "{\"execute\": \"input-send-event\", \"arguments\": {\"events\": [${events%,}]}}"
}

# Types text into the guest, one key at a time, on a US keyboard layout.
type_text() {
	local text="$1" i ch
	for ((i = 0; i < ${#text}; i++)); do
		ch="${text:i:1}"
		case "${ch}" in
			[a-z0-9]) press "${ch}" ;;
			[A-Z]) press shift "${ch,,}" ;;
			' ') press spc ;;
			'/') press slash ;;
			'?') press shift slash ;;
			'-') press minus ;;
			'_') press shift minus ;;
			'=') press equal ;;
			'+') press shift equal ;;
			'.') press dot ;;
			'>') press shift dot ;;
			',') press comma ;;
			'<') press shift comma ;;
			';') press semicolon ;;
			':') press shift semicolon ;;
			"'") press apostrophe ;;
			'"') press shift apostrophe ;;
			'|') press shift backslash ;;
			'*') press shift 8 ;;
			'&') press shift 7 ;;
			'$') press shift 4 ;;
			'#') press shift 3 ;;
			'@') press shift 2 ;;
			'!') press shift 1 ;;
			'(') press shift 9 ;;
			')') press shift 0 ;;
			*) echo "type_text: no key for '${ch}'" >&2; return 1 ;;
		esac
		sleep 0.1
	done
}

# Moves the pointer of the USB tablet to a point of the screen:
# point <x> <y> [<width> <height>]. The tablet reports positions from 0 to
# 32767 across the screen, whose size defaults to 1280 by 800, the live
# desktop's.
point() {
	local x="$1" y="$2" width="${3:-1280}" height="${4:-800}"
	local ax=$((x * 32767 / (width - 1))) ay=$((y * 32767 / (height - 1)))
	qmp "{\"execute\": \"input-send-event\", \"arguments\": {\"events\": [{\"type\": \"abs\", \"data\": {\"axis\": \"x\", \"value\": ${ax}}}, {\"type\": \"abs\", \"data\": {\"axis\": \"y\", \"value\": ${ay}}}]}}"
}

# Moves the pointer to a point of the screen, then clicks there:
# click <x> <y> [<width> <height>].
click() {
	point "$@"
	sleep 0.3
	qmp '{"execute": "input-send-event", "arguments": {"events": [{"type": "btn", "data": {"down": true, "button": "left"}}]}}'
	sleep 0.1
	qmp '{"execute": "input-send-event", "arguments": {"events": [{"type": "btn", "data": {"down": false, "button": "left"}}]}}'
}

# Clicks with a modifier key held down, such as ctrl to add an item to a
# selection: click_with <key> <x> <y> [<width> <height>].
click_with() {
	local key="$1"
	shift
	qmp "{\"execute\": \"input-send-event\", \"arguments\": {\"events\": [{\"type\": \"key\", \"data\": {\"down\": true, \"key\": {\"type\": \"qcode\", \"data\": \"${key}\"}}}]}}"
	click "$@"
	qmp "{\"execute\": \"input-send-event\", \"arguments\": {\"events\": [{\"type\": \"key\", \"data\": {\"down\": false, \"key\": {\"type\": \"qcode\", \"data\": \"${key}\"}}}]}}"
}
