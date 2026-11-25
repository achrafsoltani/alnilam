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

rm -rf build
mkdir -p "${base}/usr/lib" "${base}/etc/dpkg/origins" "${base}/etc/skel/.config" \
	"${base}/usr/share/icons/hicolor/scalable/apps" \
	"${theme}/wallpaper/contents/images" "${theme}/lockscreen/contents/images" \
	"${theme}/login" "${theme}/grub" "${splash}"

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
