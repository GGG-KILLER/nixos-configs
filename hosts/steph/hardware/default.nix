{ self, inputs, ... }:
{
  imports = [
    self.nixosModules.xbox-controller
  ]
  ++ (with inputs.nixos-hardware.nixosModules; [
    asus-battery
    common-cpu-amd
    common-cpu-amd-pstate
    common-cpu-amd-zenpower
    common-gpu-amd
    common-pc-laptop
    common-pc-laptop-ssd
  ]);

  ggg.xbox-controller.enable = true;

  # Limit battery
  hardware.asus.battery = {
    chargeUpto = 80;
    enableChargeUptoScript = true;
  };

  # Enable graphics
  hardware.graphics.enable = true;
  hardware.graphics.enable32Bit = true;

  # The RTC currently loses its time on every boot (battery/CMOS fault), so it
  # reads back the BIOS default date. Load the RTC driver in the initrd so the
  # kernel applies that bogus time before userspace starts; otherwise udev loads
  # it later and it overwrites the time systemd-timesyncd restored from its
  # saved clock file, which breaks EAP wifi (certificate "not yet valid").
  boot.initrd.kernelModules = [ "rtc_cmos" ];

  # Firmware
  services.fwupd.enable = true;
  hardware.enableRedistributableFirmware = true;
}
