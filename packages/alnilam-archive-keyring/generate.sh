#!/bin/sh
# Writes the file tree of alnilam-archive-keyring into build/: the public key
# that signs Alnilam's package repository, and the repository's entry in
# APT's sources. scripts/build-packages.sh copies identity.env, the key
# (alnilam-archive-keyring.pgp) and the repository's address (repository.env)
# into this source tree before building it, so that the source package is
# complete. Called by debian/rules.
set -eu

# shellcheck source=/dev/null
. ./identity.env
# shellcheck source=/dev/null
. ./repository.env

case "${REPO_URL}" in
	http://* | https://*) ;;
	*)
		echo "E: the repository's address must start with http:// or https://: ${REPO_URL}" >&2
		exit 1
		;;
esac
# Like Debian's own keyrings in /usr/share/keyrings, the key is a *.pgp file
# in OpenPGP's binary form, as gpg --export writes it; Debian keeps armoured
# copies in files named *.asc.
if [ ! -s alnilam-archive-keyring.pgp ]; then
	echo "E: alnilam-archive-keyring.pgp is missing or empty" >&2
	exit 1
fi
if [ "$(head -c 5 alnilam-archive-keyring.pgp)" = "-----" ]; then
	echo "E: alnilam-archive-keyring.pgp is armoured; export the key in binary form" >&2
	exit 1
fi

keyrings=build/usr/share/keyrings
sources=build/etc/apt/sources.list.d
rm -rf build
mkdir -p "${keyrings}" "${sources}"
cp alnilam-archive-keyring.pgp "${keyrings}/"

# The repository holds Alnilam's own packages, for the Debian suite that the
# system is based on. Signed-By makes APT accept the repository's index only
# when this key signed it, and keeps the key from vouching for any other
# source, as a key in /etc/apt/trusted.gpg.d would.
cat > "${sources}/alnilam.sources" <<SOURCES
# Alnilam's package repository, which carries Alnilam's own packages only:
# every other package comes from Debian. To stop using it, add the line
# "Enabled: no" to this entry.
Types: deb
URIs: ${REPO_URL}
Suites: ${DEBIAN_SUITE}
Components: main
Signed-By: /usr/share/keyrings/alnilam-archive-keyring.pgp
SOURCES
