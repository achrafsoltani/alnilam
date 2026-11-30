#!/bin/bash
# Prepares the two states of the package repository that the upgrade test
# serves to an installed system, in /work/upgrade-test: before/, with the
# packages as the image has them, and after/, with every package at a later
# version, as if an update had been published. Both are signed with the
# throwaway test key (make test-key). Runs inside the builder container, after
# a build with the test repository (see scripts/upgrade-test.sh).
set -euo pipefail

key=/work/test-key
if [ ! -s "${key}/fingerprint" ]; then
	echo "E: no test key in build/test-key: run make test-key" >&2
	exit 1
fi
if ! compgen -G "/work/packages/*-archive-keyring_*.deb" > /dev/null; then
	echo "E: build/packages has no keyring package: build with REPO_URL and REPO_KEY" >&2
	exit 1
fi
export GNUPGHOME="${key}/gnupg"
REPO_KEY_ID="$(cat "${key}/fingerprint")"
export REPO_KEY_ID
work=/work/upgrade-test
rm -rf "${work}"
mkdir -p "${work}/newer"

/src/scripts/build-repo.sh /work/packages "${work}/before"

# The later version of each binary package: the same package, unpacked and
# packed again with "+test1" appended to its version, which sorts after it.
for deb in /work/packages/*.deb; do
	tree="$(mktemp -d)"
	dpkg-deb --raw-extract "${deb}" "${tree}"
	sed -i 's/^Version: .*/&+test1/' "${tree}/DEBIAN/control"
	dpkg-deb --root-owner-group --build "${tree}" "${work}/newer/" > /dev/null
	rm -rf "${tree}"
done
/src/scripts/build-repo.sh "${work}/newer" "${work}/after"
