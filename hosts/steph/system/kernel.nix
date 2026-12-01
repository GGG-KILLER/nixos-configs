{ pkgs, ... }:
{
  # Kernel
  boot.kernelPackages = pkgs.linuxPackages_zen;

  # Scheduler
  services.scx-loader.enable = true;
  services.scx-loader.schedsPackages = [ pkgs.scx.rustscheds ];
  services.scx-loader.config.default_sched = "scx_bpfland";
}
