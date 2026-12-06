#!/bin/bash
# Checks a built image against what the project promises: its label, its boot
# files and their signatures, the installer's package pool, the live system's
# packages, the system's identity and artwork, its defaults, its boot menus,
# the package repository when the build has one, and real device nodes in its
# root filesystem. Runs inside the builder container, where /src is the
# repository and /out holds the image.
# An optional argument names the image's squashfs when it is already on disk,
# which saves extracting it from the ISO. Exits with an error if any check fails.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
name="${DISTRO_ID}-${DISTRO_VERSION}-amd64.hybrid.iso"
iso="/out/${name}"
squashfs="${1:-}"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
failures=0

pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*"; failures=$((failures + 1)); }

# Extracts one file from the image: extract <path in the ISO> <destination>.
extract() {
	xorriso -osirrox on -indev "${iso}" -extract "$1" "$2" > /dev/null 2>&1
}

echo "Checking ${iso}"

# The checksum file matches the image.
if (cd /out && sha256sum --check --status "${name}.sha256"); then
	pass "the SHA-256 checksum matches ${name}.sha256"
else
	fail "the SHA-256 checksum does not match ${name}.sha256"
fi

# The volume label comes from identity.env.
volume="$(xorriso -indev "${iso}" -pvd_info 2>/dev/null | sed -n 's/^Volume Id *: //p')"
if [ "${volume}" = "${DISTRO_NAME} ${DISTRO_VERSION}" ]; then
	pass "the volume label is \"${volume}\""
else
	fail "the volume label is \"${volume}\", not \"${DISTRO_NAME} ${DISTRO_VERSION}\""
fi

# The files that boot the image on BIOS and on UEFI, and the live system.
files="$(xorriso -indev "${iso}" -find / -type f 2>/dev/null)"
for path in /isolinux/isolinux.bin /boot/grub/efi.img /EFI/boot/bootx64.efi \
	/EFI/boot/grubx64.efi /live/vmlinuz /live/initrd.img \
	/live/filesystem.squashfs /live/filesystem.packages \
	"/dists/${DEBIAN_SUITE}/Release"; do
	if grep -Fqx "'${path}'" <<< "${files}"; then
		pass "${path} is present"
	else
		fail "${path} is missing"
	fi
done

# The Secure Boot chain: a shim signed by Microsoft, then GRUB signed by Debian.
extract /EFI/boot/bootx64.efi "${tmp}/bootx64.efi"
extract /EFI/boot/grubx64.efi "${tmp}/grubx64.efi"
if sbverify --list "${tmp}/bootx64.efi" 2>/dev/null | grep -q 'O=Microsoft Corporation'; then
	pass "bootx64.efi (the shim) carries Microsoft's signature"
else
	fail "bootx64.efi (the shim) does not carry Microsoft's signature"
fi
if sbverify --list "${tmp}/grubx64.efi" 2>/dev/null | grep -q 'Debian Secure Boot'; then
	pass "grubx64.efi (GRUB) carries Debian's signature"
else
	fail "grubx64.efi (GRUB) does not carry Debian's signature"
fi

# The pool from which Debian's installer helpers install the boot loader and
# the tools for encrypted installations, without a network connection.
for package in grub-efi grub-efi-amd64-signed shim-signed grub-pc cryptsetup \
	cryptsetup-initramfs keyutils; do
	if grep -q "^'/pool/.*/${package}_[^/]*\.deb'\$" <<< "${files}"; then
		pass "the pool has ${package}"
	else
		fail "the pool lacks ${package}"
	fi
done

# The live system carries the desktop, the installer, the three languages and
# the project's own packages.
extract /live/filesystem.packages "${tmp}/filesystem.packages"
for package in task-kde-desktop plasma-desktop calamares calamares-settings-alnilam \
	live-boot live-config linux-image-amd64 firefox-esr libreoffice-writer \
	task-english task-french-kde-desktop task-arabic-kde-desktop \
	alnilam-base alnilam-artwork; do
	if grep -q "^${package}[[:space:]]" "${tmp}/filesystem.packages"; then
		pass "the live system has ${package}"
	else
		fail "the live system lacks ${package}"
	fi
done
if grep -q "^calamares-settings-debian[[:space:]]" "${tmp}/filesystem.packages"; then
	fail "the live system still has calamares-settings-debian"
else
	pass "the live system does not have calamares-settings-debian"
fi

if [ -z "${squashfs}" ]; then
	squashfs="${tmp}/filesystem.squashfs"
	extract /live/filesystem.squashfs "${squashfs}"
fi

# Reads one file of the live system; prints the target of one symbolic link.
system_file() {
	unsquashfs -cat "${squashfs}" "$1" 2> /dev/null || true
}
system_link() {
	unsquashfs -lls "${squashfs}" "$1" 2> /dev/null | sed -n "s|.* squashfs-root/$1 -> ||p"
}

# Checks that a file of the live system holds a line: has_line <path> <line>.
has_line() {
	if grep -Fqx "$2" <<< "$(system_file "$1")"; then
		pass "/$1 has: $2"
	else
		fail "/$1 lacks: $2"
	fi
}

# Checks the target of a symbolic link: links_to <path> <target>.
links_to() {
	local target
	target="$(system_link "$1")"
	if [ "${target}" = "$2" ]; then
		pass "/$1 points to $2"
	else
		fail "/$1 points to ${target:-nothing}, not $2"
	fi
}

# The system's identity: os-release, as alnilam-base installs it and as the
# chroot hook copies it for the live image, with Debian's copy kept aside;
# the dpkg vendor; and the two diversions that the packages make.
for line in "NAME=\"${DISTRO_FULL_NAME}\"" "VERSION_ID=\"${DISTRO_VERSION}\"" "ID=${DISTRO_ID}" \
	"ID_LIKE=debian" "VERSION_CODENAME=${DEBIAN_SUITE}" "IMAGE_ID=live"; do
	has_line etc/os-release "${line}"
done
has_line usr/lib/os-release "ID=${DISTRO_ID}"
has_line usr/lib/os-release.debian "ID=debian"
links_to etc/dpkg/origins/default "${DISTRO_ID}"
has_line "etc/dpkg/origins/${DISTRO_ID}" "Vendor: ${DISTRO_NAME}"
has_line "etc/dpkg/origins/${DISTRO_ID}" "Parent: Debian"
diversions="$(system_file var/lib/dpkg/diversions | paste - - -)"
for diversion in "/usr/lib/os-release	/usr/lib/os-release.debian	alnilam-base" \
	"/usr/share/plymouth/plymouthd.defaults	/usr/share/plymouth/plymouthd.defaults.debian	alnilam-artwork" \
	"/usr/share/desktop-base/kf5-settings/kdeglobals	/usr/share/desktop-base/kf5-settings/kdeglobals.debian	alnilam-artwork"; do
	if grep -Fqx "${diversion}" <<< "${diversions}"; then
		pass "${diversion%%	*} is diverted by ${diversion##*	}"
	else
		fail "${diversion%%	*} is not diverted by ${diversion##*	}"
	fi
done

# The live session's names, the About page's settings for new users, the
# theme pack and the boot splash.
has_line "etc/live/config.conf.d/${DISTRO_ID}.conf" "LIVE_HOSTNAME=\"${DISTRO_ID}\""
has_line "etc/live/config.conf.d/${DISTRO_ID}.conf" "LIVE_USER_FULLNAME=\"${DISTRO_NAME} Live user\""
has_line etc/skel/.config/kcm-about-distrorc "LogoPath=${DISTRO_ID}-logo"
links_to etc/alternatives/desktop-theme "/usr/share/desktop-base/${DISTRO_ID}-theme"
has_line usr/share/plymouth/plymouthd.defaults "Theme=${DISTRO_ID}"

# Morocco's flag: on the boot splash, under the logo, and in the second
# wallpaper, the chart in the flag's colours with the flag's star at its centre.
has_line "usr/share/plymouth/themes/${DISTRO_ID}/${DISTRO_ID}.script" 'flag.original = Image("flag.png");'
if [ "$(system_file "usr/share/plymouth/themes/${DISTRO_ID}/flag.png" | file -b - | cut -d, -f1-2)" = "PNG image data, 96 x 64" ]; then
	pass "the boot splash has the flag, 96 by 64"
else
	fail "the boot splash lacks the flag, or it is not 96 by 64"
fi
morocco="usr/share/wallpapers/${DISTRO_NAME}Morocco"
has_line "${morocco}/metadata.json" "        \"Id\": \"${DISTRO_NAME}Morocco\","
if system_file "${morocco}/contents/images/1920x1080.svg" | grep -Fq 'stroke="#006233"'; then
	pass "the second wallpaper has the flag's star"
else
	fail "the second wallpaper lacks the flag's star"
fi

# The text console's greetings, which the 9020 chroot hook writes. agetty
# replaces \S in /etc/issue with os-release's PRETTY_NAME; /etc/issue.net
# names the system; /etc/motd is Debian's notice with the system's name, and
# must name Debian no more, even if Debian rewords its notice. The name is the
# full one, which os-release's NAME gives.
has_line etc/os-release "PRETTY_NAME=\"${DISTRO_FULL_NAME} ${DISTRO_VERSION}\""
if cmp -s <(system_file etc/issue) <(printf '\\S \\n \\l\n\n'); then
	pass "/etc/issue greets with os-release's name: \S \n \l"
else
	fail "/etc/issue is not \S \n \l followed by an empty line"
fi
if cmp -s <(system_file etc/issue.net) <(printf '%s\n' "${DISTRO_FULL_NAME}"); then
	pass "/etc/issue.net names ${DISTRO_FULL_NAME}"
else
	fail "/etc/issue.net does not name ${DISTRO_FULL_NAME} alone"
fi
motd="$(system_file etc/motd)"
if [ "${motd}" = "$(system_file usr/share/base-files/motd | sed "s|Debian GNU/Linux|${DISTRO_FULL_NAME}|g")" ]; then
	pass "/etc/motd is Debian's notice in ${DISTRO_FULL_NAME}'s name"
else
	fail "/etc/motd is not Debian's notice in ${DISTRO_FULL_NAME}'s name"
fi
if grep -Fq "${DISTRO_FULL_NAME}" <<< "${motd}" && ! grep -Fq Debian <<< "${motd}"; then
	pass "/etc/motd names ${DISTRO_FULL_NAME}, not Debian"
else
	fail "/etc/motd does not name ${DISTRO_FULL_NAME}, or still names Debian"
fi

# Security and everyday defaults (defaults.list.chroot and the answers in
# alnilam.cfg.chroot): their packages; ufw on; Debian's updates every day;
# the kernel's settings that alnilam-base adds; and Flathub's remote, whose
# key must be Flathub's own.
for package in ufw unattended-upgrades vlc fonts-crosextra-carlito fonts-crosextra-caladea \
	flatpak plasma-discover-backend-flatpak ffmpeg skanpage unrar-free; do
	if grep -q "^${package}[[:space:]]" "${tmp}/filesystem.packages"; then
		pass "the live system has ${package}"
	else
		fail "the live system lacks ${package}"
	fi
done
has_line etc/ufw/ufw.conf "ENABLED=yes"
has_line etc/default/ufw 'DEFAULT_INPUT_POLICY="DROP"'
links_to etc/systemd/system/multi-user.target.wants/ufw.service /usr/lib/systemd/system/ufw.service
for protocol in tcp udp; do
	has_line etc/ufw/user.rules "### tuple ### allow ${protocol} 1714:1764 0.0.0.0/0 any 0.0.0.0/0 in"
	has_line etc/ufw/user6.rules "### tuple ### allow ${protocol} 1714:1764 ::/0 any ::/0 in"
done
has_line etc/apt/apt.conf.d/20auto-upgrades 'APT::Periodic::Update-Package-Lists "1";'
has_line etc/apt/apt.conf.d/20auto-upgrades 'APT::Periodic::Unattended-Upgrade "1";'
for setting in "kernel.yama.ptrace_scope = 1" "kernel.kptr_restrict = 1" \
	"kernel.kexec_load_disabled = 1" "dev.tty.ldisc_autoload = 0" \
	"net.ipv4.conf.all.accept_redirects = 0" "net.ipv4.conf.default.accept_redirects = 0" \
	"net.ipv4.conf.all.secure_redirects = 0" "net.ipv4.conf.default.secure_redirects = 0" \
	"net.ipv6.conf.all.accept_redirects = 0" "net.ipv6.conf.default.accept_redirects = 0" \
	"net.ipv4.conf.all.send_redirects = 0" "net.ipv4.conf.default.send_redirects = 0"; do
	has_line "usr/lib/sysctl.d/60-${DISTRO_ID}-hardening.conf" "${setting}"
done
flathub=etc/flatpak/remotes.d/flathub.flatpakrepo
has_line "${flathub}" "Url=https://dl.flathub.org/repo/"
for line in '[remote "flathub"]' "url=https://dl.flathub.org/repo/" "gpg-verify=true" "xa.applied-remotes=flathub;"; do
	has_line var/lib/flatpak/repo/config "${line}"
done
key="$(system_file "${flathub}" | sed -n 's/^GPGKey=//p')"
base64 -d <<< "${key}" > "${tmp}/flathub.gpg" 2> /dev/null || true
fingerprint="$(GNUPGHOME="$(mktemp -d -p "${tmp}")" gpg --show-keys --with-colons "${tmp}/flathub.gpg" 2> /dev/null \
	| awk -F: '$1 == "fpr" { print $10; exit }' || true)"
if [ "${fingerprint}" = 6E5C05D979C76DAF93C081354184DD4D907A7CAE ]; then
	pass "/${flathub} holds Flathub's key, ${fingerprint}"
else
	fail "/${flathub} holds the key ${fingerprint:-none}, not Flathub's"
fi

# The installer: Alnilam's branding, which also names GRUB; GRUB's EFI folder;
# the jobs that record GRUB's disk for its upgrades on BIOS, redirect Debian's
# signed GRUB and remove the live session;
# the software page; and a packages job that is skipped offline.
has_line etc/calamares/settings.conf "branding: ${DISTRO_ID}"
for job in packagechooser grub-debconf efi-redirect remove-live; do
	has_line etc/calamares/settings.conf "  - ${job}"
done
has_line "etc/calamares/branding/${DISTRO_ID}/branding.desc" "    bootloaderEntryName: ${DISTRO_NAME}"
has_line "etc/calamares/branding/${DISTRO_ID}/branding.desc" "    productName:         ${DISTRO_FULL_NAME}"
has_line "etc/calamares/branding/${DISTRO_ID}/branding.desc" "    versionedName:       ${DISTRO_FULL_NAME} ${DISTRO_VERSION}"
has_line etc/calamares/modules/bootloader.conf "efiBootloaderId: \"${DISTRO_ID}\""
has_line etc/calamares/modules/packages.conf "skip_if_no_internet: true"
# The software page: Simple desktop and the five groups, each with its card in
# the branding folder, since a missing card leaves the page without a picture.
for id in '""' science engineering developer gaming morocco; do
	has_line etc/calamares/modules/packagechooser.conf "    - id: ${id}"
done
for card in $(system_file etc/calamares/modules/packagechooser.conf | sed -n 's/^ *screenshot: "\(.*\)"$/\1/p'); do
	if unsquashfs -lls "${squashfs}" "etc/calamares/branding/${DISTRO_ID}/${card}" 2> /dev/null | grep -q "/${card}$"; then
		pass "the software page's ${card} is in the branding folder"
	else
		fail "the software page's ${card} is missing from the branding folder"
	fi
done
# The partition module: encryption ticked by default, LUKS1, and no other
# setting, so that Calamares' own defaults, its swap among them, still apply.
for line in "enableLuksAutomatedPartitioning: true" "preCheckEncryption: true" "luksGeneration: luks1"; do
	has_line etc/calamares/modules/partition.conf "${line}"
done
settings="$(system_file etc/calamares/modules/partition.conf | grep -c -v -E '^[[:space:]]*(#|$)' || true)"
if [ "${settings}" = 3 ]; then
	pass "/etc/calamares/modules/partition.conf sets nothing else"
else
	fail "/etc/calamares/modules/partition.conf has ${settings} settings, not 3"
fi
has_line etc/calamares/modules/welcome.conf "        - internet"
has_line "usr/share/applications/calamares-install-${DISTRO_ID}.desktop" "Name=Install ${DISTRO_NAME}"
has_line etc/xdg/kscreenlockerrc "Autolock=false"

# The defaults: the login screen's theme, Debian's own with Alnilam's logo;
# Firefox ESR as the web browser; the Welcome Center's page about Alnilam, and
# its live page, with the installer's button, in the live session; and the
# tools that installed systems keep, which the image marks as chosen so that
# the installer's autoremove leaves them.
links_to etc/alternatives/sddm-debian-theme "/usr/share/sddm/themes/${DISTRO_ID}"
links_to "usr/share/sddm/themes/${DISTRO_ID}/Main.qml" "../debian-breeze/Main.qml"
has_line "usr/share/sddm/themes/${DISTRO_ID}/theme.conf" "logo=/usr/share/sddm/themes/${DISTRO_ID}/logo.svg"
if system_file "usr/share/sddm/themes/${DISTRO_ID}/logo.svg" | grep -q '<svg'; then
	pass "the login screen's logo is in place"
else
	fail "the login screen's logo is missing"
fi
for scheme in http https; do
	has_line etc/xdg/mimeapps.list "x-scheme-handler/${scheme}=firefox-esr.desktop"
done
# The introduction's picture: Alnilam's icon beside the flag of Morocco.
has_line usr/share/plasma/plasma-welcome/intro-customization.desktop "Icon=file:///usr/share/plasma/plasma-welcome/${DISTRO_ID}-intro.png"
if [ "$(system_file "usr/share/plasma/plasma-welcome/${DISTRO_ID}-intro.png" | file -b - | cut -d, -f1-2)" = "PNG image data, 1000 x 512" ]; then
	pass "the Welcome Center's picture is in place, 1000 by 512"
else
	fail "the Welcome Center's picture is missing, or it is not 1000 by 512"
fi
has_line etc/xdg/plasma-welcomerc "LiveEnvironment=true"
has_line etc/xdg/plasma-welcomerc "LiveInstaller=calamares-install-${DISTRO_ID}"
automatic="$(system_file var/lib/apt/extended_states | awk 'BEGIN { RS = "" }
	/\nAuto-Installed: 1/ { split($0, lines, "\n"); sub(/^Package: /, "", lines[1]); print lines[1] }')"
kept="$(sed -n 's/^kept="\(.*\)"$/\1/p' /src/live/config/hooks/normal/9010-kept-packages.hook.chroot)"
for package in ${kept}; do
	if ! grep -q "^${package}[[:space:]]" "${tmp}/filesystem.packages"; then
		fail "the live system lacks ${package}"
	elif grep -Fqx "${package}" <<< "${automatic}"; then
		fail "${package} is marked as installed automatically, so the installer's autoremove would take it"
	else
		pass "${package} is marked as chosen, so installed systems keep it"
	fi
done

# The global theme: Alnilam's, which desktop-base's settings now name and no
# file in /etc/xdg overrides, those settings being Debian's otherwise; the
# theme's defaults and layout, which are Debian's; its scripts, which give
# each new launcher Alnilam's logo, with nothing of the package in Debian's
# theme; its previews; the launchers' setting that the scripts write; and the
# logo, installed as an icon.
lnf="usr/share/plasma/look-and-feel/${DISTRO_ID}.desktop"
debian_lnf="usr/share/plasma/look-and-feel/org.debian.desktop"
has_line usr/share/desktop-base/kf5-settings/kdeglobals "LookAndFeelPackage=${DISTRO_ID}.desktop"
if [ "$(system_file usr/share/desktop-base/kf5-settings/kdeglobals | grep -v '^LookAndFeelPackage=' || true)" = \
	"$(system_file usr/share/desktop-base/kf5-settings/kdeglobals.debian | grep -v '^LookAndFeelPackage=' || true)" ]; then
	pass "desktop-base's KDE settings are Debian's apart from the global theme"
else
	fail "desktop-base's KDE settings differ from Debian's beyond the global theme"
fi
if grep -q '^LookAndFeelPackage=' <<< "$(system_file etc/xdg/kdeglobals)"; then
	fail "/etc/xdg/kdeglobals chooses another global theme"
else
	pass "/etc/xdg/kdeglobals chooses no other global theme"
fi
has_line "${lnf}/metadata.json" "        \"Id\": \"${DISTRO_ID}.desktop\","
for file in defaults layouts/org.kde.plasma.desktop-layout.js; do
	ours="$(system_file "${lnf}/contents/${file}")"
	if [ -n "${ours}" ] && [ "${ours}" = "$(system_file "${debian_lnf}/contents/${file}")" ]; then
		pass "the ${DISTRO_NAME} theme's ${file} is Debian's"
	else
		fail "the ${DISTRO_NAME} theme's ${file} is missing or differs from Debian's"
	fi
done
artwork_files="$(system_file var/lib/dpkg/info/alnilam-artwork.list)"
if ! grep -qx "/${lnf}/metadata.json" <<< "${artwork_files}"; then
	fail "alnilam-artwork does not install the ${DISTRO_NAME} theme"
elif grep -q "^/${debian_lnf}/" <<< "${artwork_files}"; then
	fail "alnilam-artwork installs files into Debian's theme"
else
	pass "alnilam-artwork installs the ${DISTRO_NAME} theme, and nothing into Debian's"
fi
for preview in "preview.png:PNG image data" "fullscreenpreview.jpg:JPEG image data"; do
	kind="$(system_file "${lnf}/contents/previews/${preview%%:*}" | file -b - || true)"
	if [[ "${kind}" == "${preview#*:}"* ]]; then
		pass "the theme's ${preview%%:*} is ${kind}"
	else
		fail "the theme's ${preview%%:*} is ${kind:-missing}, not ${preview#*:}"
	fi
done
for widget in kickoff kicker; do
	has_line "${lnf}/contents/plasmoidsetupscripts/org.kde.plasma.${widget}.js" \
		"applet.writeConfig(\"icon\", \"${DISTRO_ID}-logo\");"
	general="$(system_file "usr/share/plasma/plasmoids/org.kde.plasma.${widget}/contents/config/main.xml" |
		sed -n '/<group name="General">/,/<\/group>/p')"
	if grep -q '<entry name="icon" type="String">' <<< "${general}"; then
		pass "the ${widget} launcher takes its button's icon from its setting General/icon"
	else
		fail "the ${widget} launcher no longer has the setting General/icon"
	fi
done
if system_file "usr/share/icons/hicolor/scalable/apps/${DISTRO_ID}-logo.svg" | grep -q '<svg'; then
	pass "the ${DISTRO_ID}-logo icon is installed"
else
	fail "the ${DISTRO_ID}-logo icon is missing"
fi

# The boot splash must also be in the initrd, which starts with an
# uncompressed archive of processor microcode, followed by the rest of the
# initrd as one zstd-compressed archive.
extract /live/initrd.img "${tmp}/initrd.img"
offset="$(LC_ALL=C grep -obUaP '\x28\xb5\x2f\xfd' "${tmp}/initrd.img" | head -n 1 | cut -d: -f1 || true)"
initrd_files="$(tail -c +"$((${offset:-0} + 1))" "${tmp}/initrd.img" | zstd -dcq 2> /dev/null |
	cpio -t --quiet 2> /dev/null || true)"
if grep -Fqx "usr/share/plymouth/themes/${DISTRO_ID}/${DISTRO_ID}.script" <<< "${initrd_files}"; then
	pass "the initrd carries the ${DISTRO_NAME} boot splash"
else
	fail "the initrd lacks the ${DISTRO_NAME} boot splash"
fi

# The medium describes itself by the system's full name, and the GRUB menu has
# no title over the logo.
extract /.disk/info "${tmp}/info"
if [[ "$(head -n 1 "${tmp}/info")" == "${DISTRO_FULL_NAME} ${DISTRO_VERSION} "* ]]; then
	pass "/.disk/info names ${DISTRO_FULL_NAME} ${DISTRO_VERSION}"
else
	fail "/.disk/info says: $(head -n 1 "${tmp}/info")"
fi
extract /boot/grub/live-theme/theme.txt "${tmp}/theme.txt"
if grep -Fqx 'title-text: ""' "${tmp}/theme.txt"; then
	pass "the GRUB menu has no title"
else
	fail "the GRUB menu has a title: $(grep '^title-text' "${tmp}/theme.txt")"
fi

# Both boot menus start the live system after ten seconds: GRUB on UEFI, and
# ISOLINUX, which counts in tenths of a second, on BIOS.
extract /boot/grub/config.cfg "${tmp}/config.cfg"
extract /isolinux/isolinux.cfg "${tmp}/isolinux.cfg"
if grep -Fqx 'set timeout=10' "${tmp}/config.cfg"; then
	pass "the GRUB menu starts its default entry after 10 seconds"
else
	fail "the GRUB menu has no 10-second timeout"
fi
if grep -Fqx 'timeout 100' "${tmp}/isolinux.cfg"; then
	pass "the ISOLINUX menu starts its default entry after 10 seconds"
else
	fail "the ISOLINUX menu has no 10-second timeout"
fi

# The project's package repository, when the build was given one (REPO_URL and
# REPO_KEY): alnilam-archive-keyring installs the repository's key and its
# entry in APT's sources, which trusts that key for this repository alone.
if grep -q "^${DISTRO_ID}-archive-keyring[[:space:]]" "${tmp}/filesystem.packages"; then
	sources="etc/apt/sources.list.d/${DISTRO_ID}.sources"
	for line in "Types: deb" "Suites: ${DEBIAN_SUITE}" "Components: main" \
		"Signed-By: /usr/share/keyrings/${DISTRO_ID}-archive-keyring.pgp"; do
		has_line "${sources}" "${line}"
	done
	if [ -n "${REPO_URL:-}" ]; then
		has_line "${sources}" "URIs: ${REPO_URL}"
	fi
	system_file "usr/share/keyrings/${DISTRO_ID}-archive-keyring.pgp" > "${tmp}/keyring.pgp"
	mkdir -m 700 "${tmp}/gnupg"
	keys="$(GNUPGHOME="${tmp}/gnupg" gpg --batch --with-colons --show-keys "${tmp}/keyring.pgp" 2> /dev/null || true)"
	fingerprint="$(awk -F: '$1 == "fpr" { print $10; exit }' <<< "${keys}")"
	uid="$(awk -F: '$1 == "uid" { print $10; exit }' <<< "${keys}")"
	if [ -n "${fingerprint}" ]; then
		pass "the repository's key is ${fingerprint}, ${uid}"
	else
		fail "/usr/share/keyrings/${DISTRO_ID}-archive-keyring.pgp holds no OpenPGP key"
	fi
elif [ -n "${REPO_URL:-}" ]; then
	fail "the build was given a repository, but the live system lacks ${DISTRO_ID}-archive-keyring"
fi

# The root filesystem holds real device nodes, not the empty files that a
# rootless build leaves where its device mounts were.
listing="$(unsquashfs -lls "${squashfs}" dev/null dev/zero dev/full dev/random \
	dev/urandom dev/tty 2>/dev/null)"
for entry in null:1,3 zero:1,5 full:1,7 random:1,8 urandom:1,9 tty:5,0; do
	device="${entry%%:*}"
	numbers="${entry##*:}"
	line="$(grep " squashfs-root/dev/${device}\$" <<< "${listing}" || true)"
	if [[ "${line}" == c* ]] && [ "$(awk '{print $3 $4}' <<< "${line}")" = "${numbers}" ]; then
		pass "/dev/${device} is the character device ${numbers}"
	else
		fail "/dev/${device} is not the character device ${numbers}: ${line:-absent}"
	fi
done

if [ "${failures}" -gt 0 ]; then
	echo "${failures} check(s) failed"
	exit 1
fi
echo "All checks passed"
