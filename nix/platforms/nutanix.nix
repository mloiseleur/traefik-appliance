{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:
let
  kernel = config.boot.kernelPackages.kernel;
  version = kernel.modDirVersion;
  # A gateway VM has no sound card, physical GPU, radio or camera. NICs stay: passthrough and SR-IOV need them.
  drop = [
    "sound"
    "drivers/gpu/drm/amd"
    "drivers/gpu/drm/i915"
    "drivers/gpu/drm/nouveau"
    "drivers/gpu/drm/radeon"
    "drivers/gpu/drm/xe"
    "drivers/media"
    "drivers/net/wireless"
    "drivers/infiniband"
    "drivers/iio"
    "drivers/staging"
    "drivers/bluetooth"
    "net/bluetooth"
    "net/mac80211"
    "net/wireless"
  ];
  vmModules = pkgs.runCommand "${kernel.name}-modules-vm" { nativeBuildInputs = [ pkgs.kmod ]; } ''
    cp -r --no-preserve=mode ${lib.getOutput "modules" kernel} $out
    cd $out/lib/modules/${version}
    rm -r ${lib.concatMapStringsSep " " (d: "kernel/${d}") drop}
    grep -vE '^kernel/(${lib.concatStringsSep "|" drop})/' modules.order > modules.order.new
    mv modules.order.new modules.order
    find . -maxdepth 1 -name 'modules.*' ! -name 'modules.builtin*' ! -name modules.order -delete
    depmod -b $out -a ${version}
  '';
in
{
  imports = [
    "${modulesPath}/profiles/qemu-guest.nix"
    "${modulesPath}/virtualisation/disk-image.nix"
  ];

  image.efiSupport = false;

  boot.kernelParams = [
    "console=tty0"
    "console=ttyS0,115200"
  ];
  boot.growPartition = true;

  system.modulesTree = lib.mkForce ([ vmModules ] ++ config.boot.extraModulePackages);
}
