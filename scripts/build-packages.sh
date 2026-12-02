#!/bin/bash
# Builds the project's own Debian packages, from packages/, into
# /work/packages, then checks that the installer's software groups can be
# installed together. Runs inside the builder container, where /src is the
# repository (read-only) and /work the persistent build area. The brand's
# masters and identity.env are copied into each source tree before the build,
# so that every source package carries everything its binaries are made from.
# With REPO_URL (the address of the project's package repository) and REPO_KEY
# (the file, relative to the repository's root, that holds the public key
# signing it) in the environment, it also builds alnilam-archive-keyring,
# which points installed systems at that repository.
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

# Fails if a shell script in a tree does not parse: check_syntax <dir>. A
# syntax error can stay hidden, because the shell runs a script's first
# commands before it reaches the line it cannot parse.
check_syntax() {
	local file first
	while IFS= read -r -d '' file; do
		first="$(head -n 1 "${file}")"
		case "${first}" in
			'#!/bin/sh'*) sh -n "${file}" ;;
			'#!/bin/bash'* | '#!/usr/bin/env bash'*) bash -n "${file}" ;;
		esac || {
			echo "E: ${file#"$1"/} is not a valid shell script" >&2
			exit 1
		}
	done < <(find "$1" -type f -print0)
}

# Copies a source tree and its inputs: copy_source <name> <brand file>...
copy_source() {
	local name="$1" src="${out}/source/$1" version
	shift
	cp -a "/src/packages/${name}" "${src}"
	cp /src/identity.env "${src}/"
	if [ "$#" -gt 0 ]; then
		mkdir -p "${src}/artwork"
		for file in "$@"; do
			cp "/src/brand/${file}" "${src}/artwork/"
		done
	fi
	# Each changelog's version must be the project's version.
	version="$(cd "${src}" && dpkg-parsechangelog --show-field Version)"
	if [ "${version}" != "${DISTRO_VERSION}" ]; then
		echo "E: ${name}'s changelog is at version ${version}, identity.env at ${DISTRO_VERSION}" >&2
		exit 1
	fi
}

# Builds a copied source tree: build_copied <name>.
build_copied() {
	local src="${out}/source/$1"
	check_syntax "${src}"
	(cd "${src}" && dpkg-buildpackage --build=full --no-sign)
}

copy_source alnilam-base alnilam-icon.svg alnilam-wallpaper.svg \
	alnilam-wallpaper-morocco.svg flag-morocco.svg exports/alnilam-logo-dark-outlined.svg
build_copied alnilam-base
copy_source calamares-settings-alnilam alnilam-icon.svg alnilam-wallpaper.svg \
	exports/alnilam-logo-light-outlined.svg
build_copied calamares-settings-alnilam

# The keyring package, only when the build is given a repository.
if [ -n "${REPO_URL:-}" ] || [ -n "${REPO_KEY:-}" ]; then
	if [ -z "${REPO_URL:-}" ] || [ -z "${REPO_KEY:-}" ]; then
		echo "E: REPO_URL and REPO_KEY must be given together" >&2
		exit 1
	fi
	if [ ! -s "/src/${REPO_KEY}" ]; then
		echo "E: no key at ${REPO_KEY}" >&2
		exit 1
	fi
	copy_source alnilam-archive-keyring
	cp "/src/${REPO_KEY}" "${out}/source/alnilam-archive-keyring/alnilam-archive-keyring.pgp"
	printf 'REPO_URL="%s"\n' "${REPO_URL}" > "${out}/source/alnilam-archive-keyring/repository.env"
	build_copied alnilam-archive-keyring
else
	echo "No repository given (REPO_URL and REPO_KEY): alnilam-archive-keyring is not built"
fi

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
