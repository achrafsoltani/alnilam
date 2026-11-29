![Alnilam](brand/exports/alnilam-logo-light.png)

# Alnilam

Alnilam is a Linux distribution based on Debian 13 "trixie", with the KDE Plasma desktop. It is meant for three audiences at once: newcomers, developers and engineers, and users in Morocco. It is in early development and has no release yet.

## About the name

Alnilam is the central star of Orion's Belt. Its name comes from the Arabic *al-niẓām*, "the string of pearls", after the Belt's three stars standing in a row like pearls on a string. A distribution strings many packages into one arrangement, and the three stars echo the project's three audiences. The logo shows the Belt on a gold thread, with Alnilam at its centre. The full story, and how to use the brand, is in [brand/README.md](brand/README.md).

## Building the live image

The image is built with Debian's live-build inside a Debian 13 container, so the result does not depend on the host's distribution or tools. It has been built on Ubuntu 26.04 with rootless Podman 5.7.0 and GNU Make. Other Linux distributions with Podman should work as well, but none has been tried yet.

```sh
make iso
```

The build first makes the project's own packages (see below), then the image. The image and its SHA-256 checksum are written to `out/`. The build then checks the image: its label, the presence and signatures of its boot files, the installer's package pool, the live system's packages, the system's identity and artwork, the installer's settings, and its device nodes. A build succeeds only if every check passes, and `make check` runs the checks again on their own.

The first build downloads about 2 GiB of packages. It needs about 16 GiB of free space on the disk that holds the repository: 13 GiB for the build area and 2.8 GiB for the image. Podman's own storage needs about 1.17 GB for the builder and tester images together (607 MB and 688 MB, sharing a 124 MB Debian base); the builder includes Debian's packaging tools, for the project's own packages. Downloaded packages are cached in `build/`, so later builds are faster: with a warm cache, a build and its checks take 15 to 25 minutes on an 8-core, 16-thread desktop. Each build writes its own log in `build/`, and `build/build.log` points at the latest one. Because the build runs in a rootless container, some files in `build/` belong to Podman's subordinate user IDs, so remove the build area with `make clean` rather than with `rm`.

## Testing the image

```sh
make test FIRMWARE=uefi MINUTES=10
```

This boots the image in QEMU inside a second container. It saves a screenshot of the boot menu, `menu.png`, then one every 30 seconds, in `out/screens/`. It then opens a terminal in the live session for three last screenshots. `terminal.png` shows how the system booted: whether through UEFI, the kernel's lockdown state, and the firmware's Secure Boot variable where the firmware has one. `identity.png` shows the host name, the live user, `/etc/os-release` and the dpkg vendor. `about.png` shows KDE's About this System page, and `desktop.png` the bare desktop with its wallpaper. `FIRMWARE` is `bios`, `uefi` or `secureboot`. QEMU uses hardware acceleration when `/dev/kvm` is available and software emulation otherwise. Software emulation is much slower: on an 8-core desktop, the live desktop then takes about four minutes to appear (230 to 260 seconds in the tests so far).

To use the live system yourself, `make run` opens it in a QEMU window on your desktop, through its X display (UEFI by default; `FIRMWARE=bios` or `FIRMWARE=secureboot` also work). The boot menu waits for you to press Enter. Closing the window stops the machine.

### Installation tests

```sh
make install-test FIRMWARE=secureboot GROUPS="essentials morocco"
```

This installs the image with Calamares on an empty 40 GiB virtual disk, driving the installer with the keyboard and the mouse, as a person would. `GROUPS` names the software groups to choose on the installer's Software page, among `essentials`, `developer`, `engineering` and `morocco`; none is chosen by default. A small watcher started in the live session tells the test when the installer has unmounted its target. The test then boots the installed system and photographs a terminal that shows its identity, its boot loader and its packages, reinstalls GRUB as GRUB's own upgrades do, and boots once more. Every step is photographed into `out/install/<firmware>-<date>/`, next to the virtual disk. Under software emulation on an 8-core desktop, the whole test takes about an hour, of which the installation itself took 26 minutes with two software groups. With `NETWORK=off`, the machine has no network at all, which tests an offline installation; its results go to `out/install/<firmware>-offline-<date>/`. The test has passed on UEFI with Secure Boot, on UEFI and on BIOS, and on UEFI without a network, where the installer skips the chosen groups. A long test needs the host kept awake: `systemd-inhibit --what=sleep:idle make install-test …` prevents the host from suspending while the test runs.

The builds and the virtual machines may run on any of the host's CPUs. `CPUSET` keeps them on some of them, through their CPU affinity: for instance, `make iso CPUSET=0-3` builds on the first four CPUs only.

## The system's identity

Two packages of the project's own, built from `packages/alnilam-base` with every image, give the system its name and its look. `alnilam-base` installs Alnilam's `/usr/lib/os-release` in place of Debian's, through a diversion that keeps Debian's copy aside, and makes Alnilam the dpkg vendor, with Debian as its parent. It also installs the logo as an icon, for os-release and KDE's About this System page. `alnilam-artwork` adds a theme pack for Debian's desktop-base, with the wallpaper and the lock screen, login and GRUB backgrounds, and a Plymouth boot splash. Removing either package brings Debian's files back. `make packages` builds them on their own, into `build/packages/`, together with the installer's settings.

## The installer

The live image installs itself with Calamares, using settings of its own, `calamares-settings-alnilam`, which are derived from Debian's `calamares-settings-debian` 13.0.13 and built from `packages/calamares-settings-alnilam`. They bring Alnilam's branding and an "Install Alnilam" launcher on the live desktop. A Software page offers four groups of additional packages, described in English, French and Arabic: essentials for newcomers, a developer workstation, engineering and science, and language support for Morocco. The chosen groups come from Debian's mirrors, so that step is skipped when the machine has no network connection, and the installation then goes ahead without them. Once the system is installed, a step of its own, which needs no network, removes the live session's packages from it.

On installed systems GRUB carries Alnilam's name: its menu reads "Alnilam GNU/Linux", and it lives in `/EFI/alnilam` on the EFI system partition. Debian's signed GRUB, which Secure Boot needs, looks for its configuration in `/EFI/debian`, so the installer also writes a short `/EFI/debian/grub.cfg` that sends GRUB on to `/EFI/alnilam/grub.cfg`. A Debian system installed on the same partition would replace that file.

## Brand

The masters of the logo, the wallpaper and the boot menu background are SVG files in `brand/`, and `make brand` renders their PNG, PDF and outlined SVG exports in the builder container. The wallpaper is drawn by `brand/tools/wallpaper.py` from the catalogue positions of Orion's stars.

## Licence

Alnilam's scripts, packages and configuration are free software: you can redistribute and modify them under the terms of the GNU General Public License, version 2 or (at your option) any later version, whose text is in [LICENSE](LICENSE). Its artwork, that is the masters and exports in `brand/` and the images drawn for its packages, is licensed under the Creative Commons Attribution-ShareAlike 4.0 International licence, in [LICENSES/CC-BY-SA-4.0.txt](LICENSES/CC-BY-SA-4.0.txt). Files that come from other projects keep their own licences, which each package's `debian/copyright` lists: Plymouth's example theme is under the GPL, and Debian's Calamares settings are under the ISC licence, apart from a slideshow file under the GPL. None of these licences grants the right to use the Alnilam name or logo in a way that suggests the project's endorsement.

## Relationship with Debian

Alnilam is based on Debian and installs Debian's packages unmodified, from Debian's own mirrors, together with the packages built from this repository: `alnilam-base` and `alnilam-artwork`, and, on the live image only, the installer's settings. It is an independent project, neither affiliated with nor endorsed by the Debian project.
