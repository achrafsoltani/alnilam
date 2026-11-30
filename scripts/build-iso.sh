#!/bin/bash
# Builds the project's packages and the live ISO, then checks the image. Runs
# inside the builder container, where /src is the repository (read-only),
# /work the persistent build area and /out the folder that receives the image.
set -euo pipefail

# shellcheck source=/dev/null
. /src/identity.env

# One log per build; build.log always points at the latest.
log="/work/build-$(date +%Y%m%d-%H%M%S).log"
ln -sfn "${log##*/}" /work/build.log

# Runs a command and appends its output to the build log.
run() {
	"$@" 2>&1 | tee -a "${log}"
}

# Rootless Podman cannot create device nodes, so debootstrap leaves the chroot
# without /dev/zero or /dev/urandom, and with an ordinary file as /dev/null,
# which package scripts then write into and read back. Bind-mounting the
# container's own devices gives the chroot working ones. Live-build's exit
# handler unmounts everything under chroot/ at the end of each lb command, so
# the devices are mounted again before each stage that needs them.
bind_devices() {
	local root="$1" dev
	for dev in null zero full random urandom tty; do
		if ! mountpoint -q "${root}/dev/${dev}"; then
			rm -f "${root}/dev/${dev}"
			touch "${root}/dev/${dev}"
			mount --bind "/dev/${dev}" "${root}/dev/${dev}"
		fi
	done
}

# The project's own packages come first: the image installs them.
run /src/scripts/build-packages.sh

mkdir -p /work/live
cd /work/live

# Start from a clean tree with a fresh copy of the configuration, but keep the
# package cache between builds.
if [ -d config ]; then
	lb clean
fi
rm -rf auto config identity.env
cp -a /src/live/auto /src/live/config /src/identity.env .

# What the configuration takes from elsewhere: the packages, served to the
# build from a local repository; the boot menus' background, from the brand,
# outlined because the build has no Inter font; and the live session's host
# name and user's full name, which live-config reads at boot from
# /etc/live/config.conf.d (by default "debian" and "Debian Live user").
mkdir -p config/packages.chroot config/bootloaders \
	config/includes.chroot/etc/live/config.conf.d
cp /work/packages/*.deb config/packages.chroot/
# The keyring package exists only when the build is given a repository
# (scripts/build-packages.sh); the image then installs it.
if compgen -G "/work/packages/${DISTRO_ID}-archive-keyring_*.deb" > /dev/null; then
	echo "${DISTRO_ID}-archive-keyring" > config/package-lists/repository.list.chroot
fi
cp /src/brand/exports/alnilam-boot-splash-outlined.svg config/bootloaders/splash.svg
cat > "config/includes.chroot/etc/live/config.conf.d/${DISTRO_ID}.conf" <<EOF
LIVE_HOSTNAME="${DISTRO_ID}"
LIVE_USER_FULLNAME="${DISTRO_NAME} Live user"
EOF

# The stages of "lb build", run one by one so that the system chroot has
# working devices during the chroot and binary stages.
run lb config
run lb bootstrap
bind_devices chroot
run lb chroot
run lb installer

# The binary stage moves the system chroot, mounts included, inside a fresh
# copy of the cached bootstrap, runs mksquashfs there, deletes the copy with
# "rm -rf" and moves the system back. The mounts must therefore sit in the
# system chroot only, never in that copy. The copy must also come from the
# bootstrap cache: without the cache, live-build copies the system itself with
# "cp -a", which cannot recreate device files in a rootless container.
if [ ! -d cache/bootstrap ]; then
	echo "E: cache/bootstrap is missing, and the binary stage needs it" >&2
	exit 1
fi
bind_devices chroot
run lb binary
run lb source

# The packages that the live system gained and lost since the previous build.
# Updates mostly change versions, which this ignores; a change in names comes
# from an intended change, from an update such as a new kernel, or from APT
# resolving Debian's alternatives differently, which no check looks at.
package_names() {
	cut -f 1 "$1" | sed 's/:.*//' | LC_ALL=C sort -u
}
current=binary/live/filesystem.packages
previous=/work/previous-build.packages
if [ -f "${previous}" ]; then
	added="$(LC_ALL=C comm -13 <(package_names "${previous}") <(package_names "${current}") | xargs)"
	removed="$(LC_ALL=C comm -23 <(package_names "${previous}") <(package_names "${current}") | xargs)"
	echo "Packages added since the previous build: ${added:-none}" | tee -a "${log}"
	echo "Packages removed since the previous build: ${removed:-none}" | tee -a "${log}"
fi
cp "${current}" "${previous}"

image="${DISTRO_ID}-${DISTRO_VERSION}-amd64.hybrid.iso"
mv -f "${image}" /out/
cd /out
sha256sum "${image}" > "${image}.sha256"
echo "Built /out/${image}" | tee -a "${log}"

# A build succeeds only if the image passes its checks.
run /src/scripts/check-iso.sh /work/live/binary/live/filesystem.squashfs
