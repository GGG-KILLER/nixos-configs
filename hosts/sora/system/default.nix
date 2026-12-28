{ lib, pkgs, ... }:
{
  imports = [
    ./desktop
    ./nix.nix
  ];

  # Programs
  environment.systemPackages = with pkgs; [
    # Nix
    nix-output-monitor

    # Media
    ffmpeg

    # Terminal tools
    uutils-coreutils-noprefix
  ];

  # Enable mtr
  programs.mtr.enable = true;

  # Kernel params
  boot.kernelParams = [
    # ZFS-related params
    "zfs.zfs_arc_max=${toString (16 * 1024 * 1024 * 1024)}"
    "nohibernate"
  ];

  # Kernel
  boot.kernelPackages = pkgs.linuxPackages_6_18;

  # # Scheduler
  # services.scx-loader.enable = true;
  # services.scx-loader.schedsPackages = [ pkgs.scx.rustscheds ];
  # services.scx-loader.config.default_sched = "scx_lavd";
  # services.scx-loader.config.default_mode = "Gaming";

  # ZFS boot settings.
  boot.supportedFilesystems = {
    zfs = true;
    ntfs = true;
  };

  # TODO: Convert to boot.initrd.systemd.services (see bootup(7))
  # Make the root partition ephemeral
  # boot.initrd.postDeviceCommands = lib.mkAfter ''
  #   zfs rollback -r rpool/nixos/root@blank
  # '';

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.editor = false;
  boot.loader.systemd-boot.memtest86.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
}
