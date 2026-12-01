#!/bin/sh
# Writes the file trees of alnilam-base and alnilam-artwork into build/, from
# identity.env and from the brand's artwork in artwork/: scripts/build-packages.sh
# copies both into this source tree before building it, so that the source
# package is complete. Called by debian/rules. Every PNG is rendered here from
# an SVG master.
set -eu

# shellcheck source=/dev/null
. ./identity.env

base=build/alnilam-base
art=build/alnilam-artwork
theme="${art}/usr/share/desktop-base/alnilam-theme"
splash="${art}/usr/share/plymouth/themes/alnilam"
login="${art}/usr/share/sddm/themes/alnilam"
welcome="${base}/usr/share/plasma/plasma-welcome"

rm -rf build
mkdir -p "${base}/usr/lib" "${base}/etc/dpkg/origins" "${base}/etc/skel/.config" \
	"${base}/etc/xdg" "${base}/usr/share/icons/hicolor/scalable/apps" "${welcome}" \
	"${theme}/wallpaper/contents/images" "${theme}/lockscreen/contents/images" \
	"${theme}/login" "${theme}/grub" "${splash}" "${login}"

# --- alnilam-base: the system's identity -----------------------------------

# os-release(5). VERSION_CODENAME stays Debian's suite, because instructions
# for third-party repositories build their apt lines from it; ID_LIKE says
# that the system behaves like Debian. LOGO names the icon installed below.
cat > "${base}/usr/lib/os-release" <<EOF
PRETTY_NAME="${DISTRO_NAME} ${DISTRO_VERSION}"
NAME="${DISTRO_NAME}"
VERSION_ID="${DISTRO_VERSION}"
VERSION="${DISTRO_VERSION}"
VERSION_CODENAME=${DEBIAN_SUITE}
ID=${DISTRO_ID}
ID_LIKE=debian
LOGO=alnilam-logo
EOF

# The dpkg vendor, deb-origin(5). Parent: Debian keeps Debian's build
# defaults, such as its hardening flags, for packages built on the system.
cat > "${base}/etc/dpkg/origins/alnilam" <<EOF
Vendor: ${DISTRO_NAME}
Parent: Debian
EOF

# KDE's About this System page reads this file before os-release. Debian's
# copy, /etc/xdg/kcm-about-distrorc, is a conffile of desktop-base that names
# Debian's emblem and version 13, and Debian Policy forbids diverting
# conffiles; a copy in each new user's own configuration takes precedence.
cat > "${base}/etc/skel/.config/kcm-about-distrorc" <<EOF
[General]
LogoPath=alnilam-logo
Version=${DISTRO_VERSION}
EOF

# The logo as an icon, for os-release's LOGO and the About page.
cp artwork/alnilam-icon.svg "${base}/usr/share/icons/hicolor/scalable/apps/alnilam-logo.svg"
for size in 48 64 128 256; do
	mkdir -p "${base}/usr/share/icons/hicolor/${size}x${size}/apps"
	rsvg-convert -w "${size}" -h "${size}" artwork/alnilam-icon.svg \
		-o "${base}/usr/share/icons/hicolor/${size}x${size}/apps/alnilam-logo.png"
done

# The browser that the panel's launcher and web links open. Debian's defaults
# for KDE, plasma-desktop's /usr/share/applications/kde-mimeapps.list, name
# Falkon, which Debian's KDE desktop does not install, so KDE falls back to
# Konqueror. This file is read before that one and names Firefox ESR, which
# the desktop task installs; users choose another browser in System Settings
# as usual, and administrators can edit this file, a conffile.
cat > "${base}/etc/xdg/mimeapps.list" <<EOF
[Default Applications]
x-scheme-handler/http=firefox-esr.desktop
x-scheme-handler/https=firefox-esr.desktop
text/html=firefox-esr.desktop
application/xhtml+xml=firefox-esr.desktop
EOF

# The first page of KDE's Welcome Center: plasma-welcome shows this sentence
# before its own text about Plasma and KDE, and the logo in place of KDE's
# mascot. Without a URL, the image keeps KDE's link until Alnilam has a
# website. The names stay in Latin script in the Arabic text, as in the
# installer's own Arabic strings.
cat > "${welcome}/intro-customization.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Welcome to ${DISTRO_NAME}, a system built on Debian for people new to Linux, for developers and engineers, and for users in Morocco.
Name[fr]=Bienvenue dans ${DISTRO_NAME}, un système fondé sur Debian pour qui découvre Linux, pour les développeurs et les ingénieurs, et pour les utilisateurs au Maroc.
Name[ar]=مرحبًا بك في ${DISTRO_NAME}، نظام مبني على Debian للمبتدئين في Linux، وللمطوّرين والمهندسين، وللمستخدمين في المغرب.
Icon=${DISTRO_ID}-logo
Comment=${DISTRO_NAME} is the name of the central star of Orion's Belt.
Comment[fr]=${DISTRO_NAME} est le nom de l'étoile centrale de la ceinture d'Orion.
Comment[ar]=${DISTRO_NAME} هو اسم النجم الأوسط في حزام الجبّار.
EOF

# Kernel settings beyond Debian's own, which systemd-sysctl applies at every
# boot (sysctl.d(5)). The file explains each one to the people who read it.
mkdir -p "${base}/usr/lib/sysctl.d"
cat > "${base}/usr/lib/sysctl.d/60-${DISTRO_ID}-hardening.conf" <<EOF
# ${DISTRO_NAME}'s kernel settings, beyond Debian's own. To change one, write
# it in a file of the same name in /etc/sysctl.d, which then replaces this
# file, or in a file of /etc/sysctl.d whose name sorts after this one's.

# A program may inspect the memory of its own descendants only, or of a
# program that allows it, as KDE's crash reporter is allowed: a program that
# runs in a user's name cannot read the memory of the user's other programs.
# A debugger can still start a program, but attaching it to one that is
# already running needs root. Debian leaves this protection, Yama's ptrace
# scope, switched off.
kernel.yama.ptrace_scope = 1

# Kernel addresses that the kernel would show are replaced with zeros for
# processes without the CAP_SYSLOG capability.
kernel.kptr_restrict = 1

# No other kernel may be started from the running one (kexec); undoing this
# needs a reboot.
kernel.kexec_load_disabled = 1

# Only a process that may load kernel modules can make a terminal load the
# module of a line discipline, a path that past attacks on the kernel used.
dev.tty.ldisc_autoload = 0

# ICMP redirects are neither followed nor sent, so that another machine on
# the same network cannot reroute this one's traffic. ufw's own settings do
# the same while the firewall runs; these hold without it.
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.secure_redirects = 0
net.ipv4.conf.default.secure_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
EOF

# --- alnilam-artwork: a desktop-base theme pack ----------------------------

# The same layout as Debian's own theme packs, because desktop-base's
# alternatives point into whichever pack is active.
for part in wallpaper lockscreen; do
	cp artwork/alnilam-wallpaper.svg "${theme}/${part}/contents/images/1920x1080.svg"
	cp theme/wallpaper/metadata.json "${theme}/${part}/metadata.json"
	cat > "${theme}/${part}/gnome-background.xml" <<EOF
<background>
  <static>
    <duration>8640000.0</duration>
    <file>
      <size width="1920" height="1080">/usr/share/desktop-base/alnilam-theme/${part}/contents/images/1920x1080.svg</size>
    </file>
  </static>
</background>
EOF
done
cp artwork/alnilam-wallpaper.svg "${theme}/login/background.svg"
cp artwork/alnilam-wallpaper.svg "${theme}/login/background-nologo.svg"

# GRUB's backgrounds for installed systems: the wallpaper at 16:9, and its
# centre cropped to 4:3.
cp theme/grub/grub_background.sh "${theme}/grub/grub_background.sh"
rsvg-convert -w 1920 -h 1080 artwork/alnilam-wallpaper.svg -o "${theme}/grub/grub-16x9.png"
sed 's|width="1920" height="1080" viewBox="0 0 1920 1080"|width="1600" height="1200" viewBox="240 0 1440 1080"|' \
	artwork/alnilam-wallpaper.svg > build/wallpaper-4x3.svg
grep -q 'viewBox="240 0 1440 1080"' build/wallpaper-4x3.svg
rsvg-convert -w 1600 -h 1200 build/wallpaper-4x3.svg -o "${theme}/grub/grub-4x3.png"
ln -s ../../plymouth/themes/alnilam "${theme}/plymouth"

# --- alnilam-artwork: the login screen --------------------------------------

# Debian's login theme, debian-breeze from sddm-theme-debian-breeze, takes its
# background from the active theme pack but names Debian's logo directly. This
# theme is the same one with Alnilam's logo: it links to debian-breeze's QML,
# which imports its parts from the breeze theme beside it, and only its
# settings differ. It becomes SDDM's theme through the sddm-debian-theme
# alternative (alnilam-artwork.postinst), whose link Debian's SDDM uses by
# default.
ln -s ../debian-breeze/Main.qml "${login}/Main.qml"
cp artwork/alnilam-logo-dark-outlined.svg "${login}/logo.svg"
rsvg-convert -w 640 -h 360 artwork/alnilam-wallpaper.svg -o "${login}/preview.png"
cat > "${login}/theme.conf" <<EOF
[General]
showlogo=shown
showClock=true
logo=/usr/share/sddm/themes/${DISTRO_ID}/logo.svg
type=image
color=#0B1B33
fontSize=10
background=/usr/share/desktop-base/active-theme/login/background-nologo.svg
EOF
cat > "${login}/metadata.desktop" <<EOF
[SddmGreeterTheme]
Name=${DISTRO_NAME}
Description=${DISTRO_NAME}'s login screen, Debian Breeze with ${DISTRO_NAME}'s logo
Author=${DISTRO_NAME} project, after Debian Breeze by the KDE Visual Design Group and Debian artists
License=GPL-2.0-or-later; logo and preview CC-BY-SA-4.0
Type=sddm-theme
Version=${DISTRO_VERSION}
Screenshot=preview.png
MainScript=Main.qml
ConfigFile=theme.conf
Theme-Id=${DISTRO_ID}
Theme-API=2.0
QtVersion=6
EOF

# --- alnilam-artwork: the Plymouth boot splash ------------------------------

cp plymouth/alnilam.plymouth plymouth/alnilam.script "${splash}/"
rsvg-convert -w 480 artwork/alnilam-logo-dark-outlined.svg -o "${splash}/logo.png"
for image in box lock entry bullet progress_box progress_bar; do
	rsvg-convert "plymouth/${image}.svg" -o "${splash}/${image}.png"
done

# Plymouth's defaults, as Debian's except for the theme.
cat > "${art}/usr/share/plymouth/plymouthd.defaults" <<EOF
[Daemon]
Theme=alnilam
ShowDelay=0
DeviceTimeout=8
EOF

# --- alnilam-artwork: the global theme for Plasma ---------------------------

# A global theme of Alnilam's own, which System Settings lists as Alnilam:
# Debian's, org.debian.desktop from desktop-base, with Alnilam's logo on the
# start menu's button. Its defaults (Breeze's style with light windows and a
# dark panel) and its layout script are copies of Debian's, which
# scripts/check-iso.sh compares with Debian's own; whatever else a global
# theme can hold, such as the splash and the lock screen, Plasma takes from
# Breeze's theme, as it does for Debian's.
lnf="${art}/usr/share/plasma/look-and-feel/${DISTRO_ID}.desktop"
mkdir -p "${lnf}/contents/layouts" "${lnf}/contents/plasmoidsetupscripts" "${lnf}/contents/previews"
cat > "${lnf}/metadata.json" <<EOF
{
    "KPackageStructure": "Plasma/LookAndFeel",
    "KPlugin": {
        "Authors": [
            {
                "Name": "${DISTRO_NAME} project"
            }
        ],
        "Category": "",
        "Description": "Debian Breeze, with ${DISTRO_NAME}'s logo on the start menu",
        "Description[fr]": "Debian Breeze, avec le logo ${DISTRO_NAME} sur le menu de démarrage",
        "Description[ar]": "Debian Breeze، مع شعار ${DISTRO_NAME} على قائمة البدء",
        "Id": "${DISTRO_ID}.desktop",
        "License": "GPL-2.0-or-later",
        "Name": "${DISTRO_NAME}"
    }
}
EOF
cp theme/look-and-feel/defaults "${lnf}/contents/defaults"
cp theme/look-and-feel/org.kde.plasma.desktop-layout.js "${lnf}/contents/layouts/"

# KDE's two application launchers, the Application Launcher (kickoff) and the
# Application Menu (kicker), show on their button the icon that their setting
# General/icon names, KDE's start-here-kde-symbolic by default. Plasma runs
# the global theme's plasmoidsetupscripts/<widget>.js whenever it creates
# that widget: on the panel of a user's first session, and when a user adds a
# launcher or switches to the other one; it does not run them when it
# restores a saved panel, so an icon that a user chooses stays.
for widget in kickoff kicker; do
	cat > "${lnf}/contents/plasmoidsetupscripts/org.kde.plasma.${widget}.js" <<EOF
// ${DISTRO_NAME}'s logo on the button of a new launcher.
applet.currentConfigGroup = ["General"];
applet.writeConfig("icon", "${DISTRO_ID}-logo");
EOF
done

# The previews that System Settings shows: the wallpaper, at Debian's sizes.
# Plasma reads the full-screen one as JPEG, which netpbm writes.
rsvg-convert -w 640 -h 360 artwork/alnilam-wallpaper.svg -o "${lnf}/contents/previews/preview.png"
rsvg-convert -w 1920 -h 1080 artwork/alnilam-wallpaper.svg -o build/fullscreenpreview.png
pngtopam build/fullscreenpreview.png | pnmtojpeg -quality=90 > "${lnf}/contents/previews/fullscreenpreview.jpg"

# Plasma's startup takes the global theme from LookAndFeelPackage in KDE's
# settings, kdeglobals, where Debian names its own in a copy that desktop-base
# adds to the folders of system settings (its env.sh, for Plasma sessions).
# That copy, which is not a conffile, is diverted to kdeglobals.debian
# (alnilam-artwork.preinst); this one is Debian's except for the theme. The
# usual place, /etc/xdg/kdeglobals, belongs in Debian to plasma-mobile-tweaks.
mkdir -p "${art}/usr/share/desktop-base/kf5-settings"
cat > "${art}/usr/share/desktop-base/kf5-settings/kdeglobals" <<EOF
[General]
XftAntialias=true
XftHintStyle=hintslight
XftSubPixel=rgb
BrowserApplication=firefox-esr.desktop

[KDE]
LookAndFeelPackage=${DISTRO_ID}.desktop
EOF
