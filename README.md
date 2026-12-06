![Alnilam](brand/exports/alnilam-logo-light.png)

# Alnilam Linux

Alnilam Linux is a versatile Moroccan Linux system, built on Debian 13 "trixie" with the KDE Plasma desktop and secured by default, for students, teachers, scientists and engineers, and for everyday work, study and media; for people moving from Windows. It is in early development and has no release yet.

The project's website, <https://achrafsoltani.github.io/alnilam/>, shows the system in screenshots, from the boot menu to the installed desktop.

## About the name

Alnilam Linux is named after Alnilam, the central star of Orion's Belt. The star's name comes from the Arabic *al-niẓām*, "the string of pearls", after the Belt's three stars standing in a row like pearls on a string. A distribution strings many packages into one arrangement, and the name honours the Arabic astronomy behind so many star names, which suits a Moroccan system. The logo shows the Belt on a gold thread, with Alnilam at its centre. The full story, and how to use the brand, is in [brand/README.md](brand/README.md).

## Building the live image

The image is built with Debian's live-build inside a Debian 13 container, so the result does not depend on the host's distribution or tools. It has been built on Ubuntu 26.04 with rootless Podman 5.7.0 and GNU Make. Other Linux distributions with Podman should work as well, but none has been tried yet.

```sh
make iso
```

The build first makes the project's own packages (see below), then the image. The image and its SHA-256 checksum are written to `out/`. The build then checks the image: its label, the presence and signatures of its boot files, the installer's package pool, the live system's packages, the system's identity and artwork, its security and everyday defaults, the installer's settings, and its device nodes. A build succeeds only if every check passes, and `make check` runs the checks again on their own.

The first build downloads about 2 GiB of packages. It needs about 16 GiB of free space on the disk that holds the repository: 13 GiB for the build area and 2.8 GiB for the image. Podman's own storage needs about 1.20 GB for the builder and tester images together (625 MB and 702 MB, sharing a 124 MB Debian base); the builder includes Debian's packaging tools, for the project's own packages, netpbm, for a JPEG image that one of them installs, and GnuPG, which signs the package repository. Downloaded packages are cached in `build/`, so later builds are faster: with a warm cache, a build and its checks take 15 to 25 minutes on an 8-core, 16-thread desktop. Each build writes its own log in `build/`, and `build/build.log` points at the latest one. Before its checks, each build also reports the package names that the live system gained and lost since the previous build, since a change elsewhere can make APT choose differently among Debian's alternatives. Because the build runs in a rootless container, some files in `build/` belong to Podman's subordinate user IDs, so remove the build area with `make clean` rather than with `rm`.

## Testing the image

```sh
make test FIRMWARE=uefi MINUTES=10
```

This boots the image in QEMU inside a second container. It saves a screenshot of the boot menu, `menu.png`, while the menu counts down to starting the live system, then one every 30 seconds, in `out/screens/`. It then opens a terminal in the live session for the last screenshots. `terminal.png` shows how the system booted: whether through UEFI, the kernel's lockdown state, and the firmware's Secure Boot variable where the firmware has one. `identity.png` shows the host name, the live user, `/etc/os-release` and the dpkg vendor. `launcher.png` shows the global theme that Plasma applied for the live user, the folders of system settings it read that choice from, and the settings of the panel's launcher, whose icon the theme sets. `about.png` shows KDE's About this System page, `desktop.png` the bare desktop with its wallpaper, `console.png` the text console of the third virtual terminal, where the live user is logged in by itself, and `security.png` the protections in force on that console: the kernel's settings that Alnilam adds, the firewall's state and rules, and Flatpak's remotes. `FIRMWARE` is `bios`, `uefi` or `secureboot`. QEMU uses hardware acceleration when `/dev/kvm` is available and software emulation otherwise. Software emulation is much slower: on an 8-core desktop, the live desktop then takes about four minutes to appear (230 to 260 seconds in the tests so far).

To use the live system yourself, `make run` opens it in a QEMU window on your desktop, through its X display (UEFI by default; `FIRMWARE=bios` or `FIRMWARE=secureboot` also work). The boot menu starts the live system after 10 seconds; press any key to stop the countdown and choose another entry. Closing the window stops the machine.

### Installation tests

```sh
make install-test FIRMWARE=secureboot GROUPS="gaming morocco"
```

This installs the image with Calamares on an empty 40 GiB virtual disk, driving the installer with the keyboard and the mouse, as a person would. `GROUPS` names the software groups to choose on the installer's Software page, among `science`, `engineering`, `developer`, `gaming` and `morocco`; none is chosen by default. A small watcher started in the live session tells the test when the installer has unmounted its target. The test then boots the installed system and photographs a terminal that shows its identity, its boot loader and its packages, reinstalls GRUB as GRUB's own upgrades do, and boots once more. With a network, the test also fails if the first two packages of a chosen group are missing from the installed system: when its internet check fails, the installer skips the groups without stopping. Every step is photographed into `out/install/<firmware>-<date>/`, next to the virtual disk. Under software emulation on an 8-core desktop, the whole test takes about an hour, of which the installation itself took 26 minutes with two software groups. With `NETWORK=off`, the machine has no network at all, which tests an offline installation; its results go to `out/install/<firmware>-offline-<date>/`. The installer's encryption box is ticked by default, so the test types a passphrase on the Partitions page and at GRUB's prompt on every boot; `ENCRYPT=off` unticks the box, and its results go to `out/install/<firmware>-unencrypted-<date>/`. The test has passed on UEFI with Secure Boot, on UEFI and on BIOS, and on UEFI without a network, where the installer skips the chosen groups. A long test needs the host kept awake: `systemd-inhibit --what=sleep:idle make install-test …` prevents the host from suspending while the test runs.

### Upgrade tests

```sh
make test-key
make iso REPO_URL=http://10.0.2.2:8000/ REPO_KEY=build/test-key/alnilam-archive-keyring.pgp
make install-test FIRMWARE=secureboot
make upgrade-test
```

`make upgrade-test` checks that an installed system receives updates of Alnilam's packages from the project's package repository (see Updates below). `make test-key` makes a throwaway signing key in `build/test-key`, for tests only. An image built with that key and the address above, at which the test machines reach the test's web server, points installed systems at a test repository. The upgrade test signs that repository twice with the test key: once with the packages as the image has them, and once with every package at a later version, as an update would leave it. It then boots the latest system that `make install-test` installed, typing its passphrase when that test encrypted it, on an overlay that leaves its disk untouched, serves it both states in turn, and checks from inside it that APT verifies the repository, that it upgrades every Alnilam package, and that the system boots again. The screenshots and the guest's report go to `out/upgrade/`; `INSTALLED` names another installation, a folder of `out/install/`. The test has passed on a system installed under Secure Boot: APT verified the test repository and upgraded all three of Alnilam's packages on the system, the system kept its name and its diversions, and it booted again. It takes about half an hour under software emulation.

The builds and the virtual machines may run on any of the host's CPUs. `CPUSET` keeps them on some of them, through their CPU affinity: for instance, `make iso CPUSET=0-3` builds on the first four CPUs only.

## The system's identity

Two packages of the project's own, built from `packages/alnilam-base` with every image, give the system its name and its look. `alnilam-base` installs Alnilam's `/usr/lib/os-release` in place of Debian's, through a diversion that keeps Debian's copy aside, and makes Alnilam the dpkg vendor, with Debian as its parent. It also installs the logo as an icon, for os-release and KDE's About this System page, introduces Alnilam on the first page of KDE's Welcome Center, with its icon beside the flag of Morocco, and makes Firefox ESR the default web browser, where Debian's settings for KDE name Falkon, which is not installed. `alnilam-artwork` adds a theme pack for Debian's desktop-base, with the wallpaper and the lock screen, login and GRUB backgrounds, a login screen theme, which is Debian's own with Alnilam's logo, and a Plymouth boot splash, with the flag of Morocco under the logo. A second wallpaper, which System Settings offers beside the default, charts the same stars in the colours of Morocco's flag, with the flag's star at the Belt's centre. It also installs a global theme for KDE Plasma, which System Settings lists as Alnilam: Debian's own, with Alnilam's logo on the button of the application launchers. Plasma sets the logo whenever it creates a launcher, so that a launcher a user adds later carries it too, while an icon the user chooses stays. The theme becomes the default through a diversion of desktop-base's KDE settings, which name Debian's theme. Removing either package brings Debian's files back. `make packages` builds them on their own, into `build/packages/`, together with the installer's settings and, when given a repository, its keyring package.

The text console greets in Alnilam's name as well. A hook of the image's build, `live/config/hooks/normal/9020-console-greetings.hook.chroot`, writes `/etc/issue`, where the console replaces `\S` with the system's name from os-release, `/etc/issue.net`, and `/etc/motd`, which is Debian's notice with Alnilam's name. The first two are configuration files of Debian's base-files package: edited in the image, as an administrator would edit them, they stay through Debian's updates, and dpkg asks before replacing one only when Debian changes its own version of the file.

## Security and everyday defaults

Every system is hardened and equipped beyond Debian's desktop defaults. The firewall, ufw, is on from the first boot: it refuses incoming connections except on the ports of KDE Connect, which pairs phones, and System Settings' Firewall page manages it. Debian's updates install themselves every day through unattended-upgrades, which by Debian's default takes both the security updates and the updates of each point release. `alnilam-base` tightens some of the kernel's settings, in `/usr/lib/sysctl.d/60-alnilam-hardening.conf`: a program may inspect only its own descendants, kernel addresses stay hidden, no other kernel may be started from the running one, and ICMP redirects are neither followed nor sent. Debian's kernel already keeps its log, its performance counters and BPF from ordinary users.

The system also has VLC, the Carlito and Caladea fonts, which have the metrics of Calibri and Cambria, FFmpeg, Skanpage for scanning, unrar-free for RAR archives, and Flatpak, so that Discover offers Flathub's applications as well as Debian's packages. Flathub's applications come from outside Debian and its security support. A hook of the build, `live/config/hooks/normal/9030-flathub.hook.chroot`, fetches Flathub's remote file and stops unless its key is Flathub's signing key. The additional packages are listed in `live/config/package-lists/defaults.list.chroot`, and the answers that switch the firewall and the updates on are in `live/config/preseed/alnilam.cfg.chroot`.

## The installer

The live image installs itself with Calamares, using settings of its own, `calamares-settings-alnilam`, which are derived from Debian's `calamares-settings-debian` 13.0.13 and built from `packages/calamares-settings-alnilam`. They bring Alnilam's branding and an "Install Alnilam" launcher on the live desktop. A Software page offers five groups of additional packages, one for each kind of use, described in English, French and Arabic: mathematics and science, engineering, a developer workstation, gaming, and language support for Morocco. Its first item, Simple desktop, installs the system as the live session shows it, and adds nothing. The Gaming group brings games from Debian, GameMode and support for Steam's controllers; Steam itself comes from Flathub, through Discover. The chosen groups come from Debian's mirrors, so that step is skipped when the machine has no network connection, and the installation then goes ahead without them. The Partitions page has its encryption box ticked from the start, so that an installed system's disk is encrypted with LUKS unless its user unticks the box: GRUB then asks for the passphrase at every boot, and the system opens its disk with a key file that the installer puts in its initramfs. In the live session, KDE's Welcome Center shows its live page, with a button that starts the installer. Once the system is installed, a step of its own, which needs no network, removes the live session's packages from it. The installed system keeps the laptop tools, Bluetooth, lsb_release, lsof and time, which the live session brings in: a hook of the image's build, `live/config/hooks/normal/9010-kept-packages.hook.chroot`, marks them as chosen, so that the clean-up leaves them.

On installed systems GRUB carries Alnilam's name: its menu reads "Alnilam GNU/Linux", and it lives in `/EFI/alnilam` on the EFI system partition. Debian's signed GRUB, which Secure Boot needs, looks for its configuration in `/EFI/debian`, so the installer also writes a short `/EFI/debian/grub.cfg` that sends GRUB on to `/EFI/alnilam/grub.cfg`. A Debian system installed on the same partition would replace that file.

## Updates

Debian's mirrors provide every package of an Alnilam system except Alnilam's own. Those are to come from a package repository of the project's own, which carries them alone, with their source packages; it is not published yet. Given the repository's address and the file that holds its public key, `make iso REPO_URL=… REPO_KEY=…` builds one more package, `alnilam-archive-keyring`, and installs it in the image. It puts the key in `/usr/share/keyrings/alnilam-archive-keyring.pgp` and the repository's entry in `/etc/apt/sources.list.d/alnilam.sources`, whose `Signed-By` field makes APT trust that key for this repository alone. Without the two variables, the image has no repository. `scripts/build-repo.sh` builds the repository from the packages in `build/packages/`, with Debian's layout, and signs its index with GnuPG.

## Brand

The masters of the logo, the wallpaper and the boot menu background are SVG files in `brand/`, and `make brand` renders their PNG, PDF and outlined SVG exports in the builder container. The wallpaper is drawn by `brand/tools/wallpaper.py` from the catalogue positions of Orion's stars.

## Website

The website is a single page that GitHub Pages publishes from the `docs/` folder of the `main` branch. Its screenshots come from the boot and installation tests described above, and its logo and icon are copies of the brand's exports. It serves its own copy of the Inter typeface, so that a visit to it requests nothing from any other site.

## Licence

Alnilam's scripts, packages and configuration are free software: you can redistribute and modify them under the terms of the GNU General Public License, version 2 or (at your option) any later version, whose text is in [LICENSE](LICENSE). Its artwork, that is the masters and exports in `brand/` and the images drawn for its packages, is licensed under the Creative Commons Attribution-ShareAlike 4.0 International licence, in [LICENSES/CC-BY-SA-4.0.txt](LICENSES/CC-BY-SA-4.0.txt). The exception is its drawing of the flag of Morocco, a state's emblem, which the project dedicates to the public domain under CC0 1.0, in [LICENSES/CC0-1.0.txt](LICENSES/CC0-1.0.txt). Files that come from other projects keep their own licences, which each package's `debian/copyright` lists: Plymouth's example theme is under the GPL, and Debian's Calamares settings are under the ISC licence, apart from a slideshow file under the GPL. The website in `docs/` follows the same division: its page is under the GPL, and its screenshots are under CC BY-SA 4.0, apart from what they show of other projects' software, which keeps its own licences. The Inter typeface, which the website uses, is under the SIL Open Font License 1.1, whose text is in [docs/fonts/LICENSE.txt](docs/fonts/LICENSE.txt). None of these licences grants the right to use the Alnilam name or logo in a way that suggests the project's endorsement.

## Relationship with Debian

Alnilam is based on Debian and installs Debian's packages unmodified, from Debian's own mirrors, together with the packages built from this repository: `alnilam-base` and `alnilam-artwork`, `alnilam-archive-keyring` when the image has a repository, and, on the live image only, the installer's settings. It is an independent project, neither affiliated with nor endorsed by the Debian project.

Linux® is the registered trademark of Linus Torvalds in the U.S. and other countries.
