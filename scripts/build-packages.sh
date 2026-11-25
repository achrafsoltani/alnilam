#!/bin/bash
# Builds the project's own Debian packages, from packages/, into
# /work/packages, then checks that the installer's software groups can be
# installed together. Runs inside the builder container, where /src is the
# repository (read-only) and /work the persistent build area. The brand's
# masters and identity.env are copied into each source tree before the build,
# so that every source package carries everything its binaries are made from.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
out=/work/packages
rm -rf "${out}"
mkdir -p "${out}/source"

# The packages carry the project's name in their own names and paths: it must
# agree with identity.env.
if [ "${DISTRO_ID}" != alnilam ]; then
	echo "E: the packages in packages/ are written for DISTRO_ID=alnilam, not ${DISTRO_ID}" >&2
	exit 1
fi

# Copies a source tree and its inputs: build_source <name> <brand file>...
build_source() {
	local name="$1" src="${out}/source/$1" version
	shift
	cp -a "/src/packages/${name}" "${src}"
	cp /src/identity.env "${src}/"
	mkdir -p "${src}/artwork"
	for file in "$@"; do
		cp "/src/brand/${file}" "${src}/artwork/"
	done
	# Each changelog's version must be the project's version.
	version="$(cd "${src}" && dpkg-parsechangelog --show-field Version)"
	if [ "${version}" != "${DISTRO_VERSION}" ]; then
		echo "E: ${name}'s changelog is at version ${version}, identity.env at ${DISTRO_VERSION}" >&2
		exit 1
	fi
	(cd "${src}" && dpkg-buildpackage --build=full --no-sign)
}

build_source alnilam-base alnilam-icon.svg alnilam-wallpaper.svg \
	exports/alnilam-logo-dark-outlined.svg
build_source calamares-settings-alnilam alnilam-icon.svg alnilam-wallpaper.svg \
	exports/alnilam-logo-light-outlined.svg

mv "${out}/source/"*.deb "${out}/"
ls -l "${out}"/*.deb

# The installer installs the chosen groups with apt-get install, which fails
# the whole installation if one package cannot be installed. Simulate
# installing every group at once against Debian's archive.
mapfile -t groups < <(sed -n 's/^        - \([a-z0-9][a-z0-9.+-]*\)$/\1/p' \
	/src/packages/calamares-settings-alnilam/calamares/modules/packagechooser.conf)
echo "Checking that the ${#groups[@]} packages of the software groups install together"
apt-get update -qq
apt-get install --simulate --quiet=2 "${groups[@]}" > /dev/null
echo "The software groups install together"
