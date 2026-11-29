#!/usr/bin/env python3
"""Records in debconf the disk on which the installer put GRUB, on BIOS.

Calamares' bootloader job runs grub-install on the disk the partition page
chose (bootLoader.installPath), but leaves grub-pc's debconf question
grub-pc/install_devices empty. grub-pc's maintainer script then stops at
every upgrade of GRUB: "You must correct your GRUB install devices before
proceeding", and without a terminal it cannot go on. This job gives the
question the same disk, under a stable /dev/disk/by-id name where one exists,
as grub-pc's own maintainer script names disks (its device_to_id function).
On EFI systems it does nothing.
"""
import os

import libcalamares


def pretty_name():
    return "Recording where GRUB is installed"


def stable_name(device):
    """Returns a /dev/disk/by-id name for the device, or the device itself."""
    by_id = "/dev/disk/by-id"
    target = os.path.realpath(device)
    if os.path.isdir(by_id):
        for name in sorted(os.listdir(by_id)):
            path = os.path.join(by_id, name)
            if os.path.realpath(path) == target:
                return path
    return device


def run():
    if libcalamares.globalstorage.value("firmwareType") == "efi":
        return None
    boot_loader = libcalamares.globalstorage.value("bootLoader")
    if not boot_loader or not boot_loader.get("installPath"):
        libcalamares.utils.warning("No boot loader location: grub-pc/install_devices left unanswered")
        return None
    device = stable_name(boot_loader["installPath"])
    answer = "grub-pc grub-pc/install_devices multiselect {}".format(device)
    exit_code = libcalamares.utils.target_env_call(
        ["sh", "-c", "echo '{}' | debconf-set-selections".format(answer)])
    if exit_code != 0:
        libcalamares.utils.warning("debconf-set-selections failed ({}): {}".format(exit_code, answer))
    else:
        libcalamares.utils.debug("Recorded in debconf: {}".format(answer))
    return None
