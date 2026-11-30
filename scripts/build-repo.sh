#!/bin/bash
# Builds the project's package repository from built packages, and signs it:
# build-repo.sh <packages folder> <repository folder>. The packages folder
# holds binary packages, and may hold their source packages in source/, as
# scripts/build-packages.sh leaves them in /work/packages. The repository has
# Debian's layout, for one suite (identity.env's DEBIAN_SUITE) and one
# component (main): the packages in pool/, and in dists/ their indices and a
# Release file that lists the indices' checksums, signed inline (InRelease)
# and apart (Release.gpg). The key that signs it is the one whose fingerprint
# is REPO_KEY_ID, in the GnuPG home GNUPGHOME. Runs inside the builder
# container.
set -euo pipefail
shopt -s nullglob

# shellcheck source=/dev/null
. /src/identity.env
packages="$1"
repo="$2"
: "${GNUPGHOME:?GNUPGHOME must name the GnuPG home that holds the signing key}"
: "${REPO_KEY_ID:?REPO_KEY_ID must give the fingerprint of the signing key}"
export GNUPGHOME
suite="${DEBIAN_SUITE}"
dist="dists/${suite}"

rm -rf "${repo}"
mkdir -p "${repo}/${dist}/main/binary-amd64" "${repo}/${dist}/main/source"

# Every package goes to pool/main/<initial>/<source package>/, with the files
# of its source package.
debs=("${packages}"/*.deb)
if [ "${#debs[@]}" -eq 0 ]; then
	echo "E: no packages in ${packages}" >&2
	exit 1
fi
for deb in "${debs[@]}"; do
	# The dollar sign belongs to dpkg-deb's format, not to the shell.
	# shellcheck disable=SC2016
	source="$(dpkg-deb --show --showformat='${source:Package}' "${deb}")"
	mkdir -p "${repo}/pool/main/${source:0:1}/${source}"
	cp "${deb}" "${repo}/pool/main/${source:0:1}/${source}/"
done
for dsc in "${packages}"/source/*.dsc; do
	source="$(sed -n 's/^Source: //p' "${dsc}")"
	dir="${repo}/pool/main/${source:0:1}/${source}"
	mkdir -p "${dir}"
	cp "${dsc}" "${dir}/"
	awk '/^Files:/ { listing = 1; next } /^[^ ]/ { listing = 0 } listing { print $3 }' "${dsc}" |
		while read -r file; do
			cp "${packages}/source/${file}" "${dir}/"
		done
done

# The indices, and the Release file that vouches for them. The Release file
# has no Valid-Until field, so a repository that does not change needs no new
# signature to stay valid.
cd "${repo}"
apt-ftparchive --arch amd64 packages pool/main > "${dist}/main/binary-amd64/Packages"
# -qq leaves out the notes that no override file assigns the source packages
# a section and a priority; apt installs and upgrades without them.
apt-ftparchive -qq sources pool/main > "${dist}/main/source/Sources"
xz --keep "${dist}/main/binary-amd64/Packages" "${dist}/main/source/Sources"
apt-ftparchive \
	-o APT::FTPArchive::Release::Origin="${DISTRO_NAME}" \
	-o APT::FTPArchive::Release::Label="${DISTRO_NAME}" \
	-o APT::FTPArchive::Release::Suite="${suite}" \
	-o APT::FTPArchive::Release::Codename="${suite}" \
	-o APT::FTPArchive::Release::Architectures=amd64 \
	-o APT::FTPArchive::Release::Components=main \
	-o APT::FTPArchive::Release::Description="${DISTRO_NAME}'s own packages, for Debian ${suite}" \
	release "${dist}" > /tmp/Release
mv /tmp/Release "${dist}/Release"
gpg --batch --yes --local-user "${REPO_KEY_ID}" --clearsign \
	--output "${dist}/InRelease" "${dist}/Release"
gpg --batch --yes --local-user "${REPO_KEY_ID}" --armor --detach-sign \
	--output "${dist}/Release.gpg" "${dist}/Release"
gpgconf --kill gpg-agent

echo "Built and signed ${repo}, with the key ${REPO_KEY_ID}:"
sed -n 's/^Package: /  /p; s/^Version: /    /p' "${dist}/main/binary-amd64/Packages"
