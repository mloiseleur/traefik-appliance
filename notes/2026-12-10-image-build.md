# How the flake builds the qcow2 image

Date: 2026-12-10.

## Decision

The output `qcow2` calls `nixos/lib/make-disk-image.nix` directly, with
`copyChannel = false` and the format `qcow2-compressed`. The platform module
`nix/platforms/nutanix.nix` imports `virtualisation/disk-image.nix` with
`image.efiSupport = false`. This gives the same root file system, GRUB for
legacy BIOS, `growPartition` and `autoResize` as `system.build.images.qemu`.

## Reason

`system.build.images.qemu` gave a qcow2 file of 2.2 GiB:

- It copies the nixpkgs source into the image as a channel (207 MiB). The VM
  has no Nix, so nothing reads it.
- It does not compress the clusters.

The direct call gives 662 MiB. AHV and `qemu-img` read compressed qcow2 files.

A NixOS configuration without the disk-image module also fails `nix flake check`:
GRUB has no device. The import of the module in the platform module fixes this.

## Check

The release image booted in QEMU with KVM, a virtio-scsi disk, a config drive
on an IDE CD-ROM and legacy BIOS. The console showed the host name of the
user-data, `appliance: identity ssh-ed25519 ...` and
`appliance: parameters applied`. growpart and the root file system resize ran.

## Size

Date: 2026-12-14.

The image went from 681 MiB to 604 MiB:

- `profiles/minimal.nix` removes man-db, fontconfig and shared-mime-info.
- git-sync uses `gitMinimal`.
- The platform module removes the kernel modules of hardware that a VM does
  not have: 144 MB to 71 MB. The modules are xz files, so the qcow2
  compression does not make them smaller.

What did not work:

- `profiles/perlless.nix` disables GRUB. The image then has no boot loader.
- Without that profile, Perl stays: the toplevel keeps a reference to the
  GRUB install script. `userborn` and the `/etc` overlay then save nothing.

The largest parts that stay, compressed: the binaries (134 MB), Python for
cloud-init (73 MB), the kernel modules (66 MB) and the initrd (29 MB).

If a VM does not find a disk or a NIC, examine the `drop` list in
`nix/platforms/nutanix.nix`. The VM tests import only `nix/modules`, so they
do not use this list.
