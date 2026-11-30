#!/bin/bash
# Makes a throwaway key for testing the project's package repository, in
# /work/test-key: its GnuPG home (gnupg/), its public key in binary form
# (alnilam-archive-keyring.pgp, to give as REPO_KEY) and its fingerprint.
# The key is for test repositories only, never for anything published, and its
# user ID says so; it expires after 90 days. An existing test key is kept.
# Runs inside the builder container, where /work is the build area.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env
dir=/work/test-key
if [ -s "${dir}/fingerprint" ]; then
	echo "Keeping the test key in build/test-key: $(cat "${dir}/fingerprint")"
	exit 0
fi
rm -rf "${dir}"
mkdir -p "${dir}/gnupg"
chmod 700 "${dir}/gnupg"
export GNUPGHOME="${dir}/gnupg"
gpg --batch --quiet --passphrase '' --quick-gen-key \
	"${DISTRO_NAME} test key (throwaway, never for a publication) <test@example.com>" \
	ed25519 sign 90d
gpg --batch --list-keys --with-colons | awk -F: '$1 == "fpr" { print $10; exit }' > "${dir}/fingerprint"
gpg --batch --export "$(cat "${dir}/fingerprint")" > "${dir}/${DISTRO_ID}-archive-keyring.pgp"
gpgconf --kill gpg-agent
echo "Made the test key in build/test-key: $(cat "${dir}/fingerprint"), valid for 90 days"
