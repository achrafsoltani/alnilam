#!/bin/sh
# Renders the installer's images into build/ from SVG masters, and writes its
# branding description from identity.env. scripts/build-packages.sh copies
# identity.env and the brand's masters into this source tree before building
# it. Called by debian/rules.
set -eu

# shellcheck source=/dev/null
. ./identity.env

out=build/branding
rm -rf build
mkdir -p "${out}"

# The icon, for the installer's window and for the "Install Alnilam" launcher.
rsvg-convert -w 256 -h 256 artwork/alnilam-icon.svg -o "${out}/alnilam-logo.png"
rsvg-convert -w 256 -h 256 artwork/alnilam-icon.svg -o build/install-alnilam.png

# The welcome page's logo, for its light background.
rsvg-convert -w 914 artwork/alnilam-logo-light-outlined.svg -o "${out}/welcome.png"

# The slide shown while the system installs: the wallpaper, cropped to 5:3.
sed 's|width="1920" height="1080" viewBox="0 0 1920 1080"|width="1800" height="1080" viewBox="60 0 1800 1080"|' \
	artwork/alnilam-wallpaper.svg > build/slide1.svg
grep -q 'viewBox="60 0 1800 1080"' build/slide1.svg
rsvg-convert -w 800 -h 480 build/slide1.svg -o "${out}/slide1.png"

# The cards of the software page.
for card in none science engineering developer gaming morocco; do
	rsvg-convert -w 600 -h 400 "artwork/card-${card}.svg" -o "${out}/card-${card}.png"
done

# The branding. The product name and the versioned name are the full name; the
# short ones are the short name. bootloaderEntryName also names GRUB: the
# grubcfg job writes it into GRUB_DISTRIBUTOR, to which Debian's menu adds
# "GNU/Linux". The project has no website yet, so no URLs.
cat > "${out}/branding.desc" <<EOF
---
componentName:   alnilam
welcomeStyleCalamares: true
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 800px,580px
windowPlacement: center
strings:
    productName:         ${DISTRO_FULL_NAME}
    shortProductName:    ${DISTRO_NAME}
    version:             ${DISTRO_VERSION}
    shortVersion:        ${DISTRO_VERSION}
    versionedName:       ${DISTRO_FULL_NAME} ${DISTRO_VERSION}
    shortVersionedName:  ${DISTRO_NAME} ${DISTRO_VERSION}
    bootloaderEntryName: ${DISTRO_NAME}
sidebar: widget
navigation: widget
images:
    productLogo:         "alnilam-logo.png"
    productIcon:         "alnilam-logo.png"
    productWelcome:      "welcome.png"
slideshow:               "show.qml"
style:
   SidebarBackground:    "#0B1B33"
   SidebarText:          "#F5F8FF"
   SidebarTextCurrent:   "#E8B547"
   SidebarBackgroundCurrent: "#17345F"
slideshowAPI: 2
EOF
