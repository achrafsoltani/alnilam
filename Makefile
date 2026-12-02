# Builds the live image inside a Debian 13 container with Podman, and boots it
# in QEMU inside a second container.

DISTRO_ID := $(shell . ./identity.env && echo $$DISTRO_ID)
BUILDER   := localhost/$(DISTRO_ID)-builder:trixie
TESTER    := localhost/$(DISTRO_ID)-tester:trixie
FIRMWARE  ?= bios
MINUTES   ?= 10
GROUPS    ?=
NETWORK   ?= on
ENCRYPT   ?= on
KVM       := $(if $(wildcard /dev/kvm),--device /dev/kvm,)

# CPUSET keeps the heavy jobs (builds and virtual machines) on some of the
# host's CPUs, for instance off a core that fails under sustained load (and
# off both of its threads, with SMT): make iso CPUSET=0-4,6-12,14,15. It sets
# podman's CPU affinity, which the container's processes inherit: rootless
# Podman's --cpuset-cpus needs the cgroup cpuset controller, which systemd
# does not delegate to users by default.
CPUSET    ?=
PIN       := $(if $(CPUSET),taskset --cpu-list $(CPUSET),)

XAUTH     := $(if $(XAUTHORITY),--volume "$(XAUTHORITY)":/tmp/.Xauthority:ro --env XAUTHORITY=/tmp/.Xauthority,)

# The project's package repository: REPO_URL is its address and REPO_KEY the
# file, relative to this folder, that holds its public key in binary form.
# Given together, they make the build include alnilam-archive-keyring, which
# points installed systems at the repository; without them, the image has no
# repository. For the tests, make test-key makes a throwaway key, and the
# test machines see the test's web server at http://10.0.2.2:8000/.
REPO_URL  ?=
REPO_KEY  ?=
REPO_ENV  := --env REPO_URL="$(REPO_URL)" --env REPO_KEY="$(REPO_KEY)"
# The installation that make upgrade-test upgrades: a folder of out/install/,
# by default the latest.
INSTALLED ?=

.PHONY: all builder tester packages iso check test install-test run brand clean \
	test-key upgrade-test

all: iso

builder:
	podman build --tag $(BUILDER) builder

tester:
	podman build --tag $(TESTER) tester

# Checks the built image (make iso already runs these checks at its end).
check: builder
	podman run --rm $(REPO_ENV) \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/out":/out:ro \
		$(BUILDER) /src/scripts/check-iso.sh

# Boots the image, saves a screenshot every 30 seconds in out/screens/, then
# shows in a terminal how the guest booted. FIRMWARE is bios, uefi or
# secureboot; MINUTES is the length of the screenshot phase.
test: tester
	$(PIN) podman run --rm $(KVM) \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/out":/out \
		$(TESTER) /src/scripts/boot-test.sh $(FIRMWARE) $(MINUTES)

# Installs the image on an empty virtual disk with Calamares, boots the
# installed system and checks it, reinstalls GRUB as its upgrades do and boots
# again; screenshots in out/install/. FIRMWARE is bios, uefi or secureboot;
# GROUPS lists the software groups to choose: science, engineering,
# developer, gaming, morocco. NETWORK=off gives the machine no network at all.
# ENCRYPT=off unticks the installer's encryption box, which is ticked by
# default; otherwise the test types the passphrase at every boot.
install-test: tester
	$(PIN) podman run --rm $(KVM) --env NETWORK="$(NETWORK)" --env ENCRYPT="$(ENCRYPT)" \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/out":/out \
		$(TESTER) /src/scripts/install-test.sh $(FIRMWARE) $(GROUPS)

# Opens the image in a QEMU window, through the host's X display, for
# interactive use. FIRMWARE is bios, uefi (the default here) or secureboot.
run: FIRMWARE = uefi
run: tester
	$(PIN) podman run --rm --replace --name $(DISTRO_ID)-run $(KVM) $(XAUTH) \
		--env DISPLAY="$(DISPLAY)" \
		--volume /tmp/.X11-unix:/tmp/.X11-unix:ro \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/out":/out:ro \
		$(TESTER) /src/scripts/run-vm.sh $(FIRMWARE)

# Builds the project's own packages into build/packages/ (make iso builds
# them too, before the image).
packages: builder
	mkdir -p build
	$(PIN) podman run --rm $(REPO_ENV) \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/build":/work \
		$(BUILDER) /src/scripts/build-packages.sh

iso: builder
	mkdir -p build out
	$(PIN) podman run --rm --privileged $(REPO_ENV) \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/build":/work \
		--volume "$(CURDIR)/out":/out \
		$(BUILDER) /src/scripts/build-iso.sh

# Makes a throwaway key for testing the package repository, in
# build/test-key; it is never to sign anything published.
test-key: builder
	mkdir -p build
	podman run --rm \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/build":/work \
		$(BUILDER) /src/scripts/make-test-key.sh

# Tests that an installed system receives updates from the package
# repository: signs the repository as the image has it and as a later update
# would leave it, with the test key, then boots the system installed from an
# image built with make iso REPO_URL=http://10.0.2.2:8000/
# REPO_KEY=build/test-key/alnilam-archive-keyring.pgp and serves it both.
upgrade-test: builder tester
	podman run --rm \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/build":/work \
		$(BUILDER) /src/scripts/upgrade-repos.sh
	$(PIN) podman run --rm $(KVM) \
		--volume "$(CURDIR)":/src:ro \
		--volume "$(CURDIR)/out":/out \
		$(TESTER) /src/scripts/upgrade-test.sh $(INSTALLED)

# Renders the brand's exports (PNG, PDF and outlined SVG) from its SVG
# masters, in the builder container, which has rsvg-convert and the Inter font.
brand: builder
	podman run --rm --volume "$(CURDIR)/brand":/brand $(BUILDER) sh /brand/tools/export.sh

# The build area holds files owned by the container's sub-UIDs, so it is
# removed from inside Podman's user namespace.
clean:
	podman unshare rm -rf build
