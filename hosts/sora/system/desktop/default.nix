{ pkgs, ... }:
{
  imports = [
    ./programs.nix
  ];

  # Audio
  ggg.audio.disabledDevices = [
    "alsa_card.usb-Sonix_Technology_Co.__Ltd._USB_2.0_Camera_SN0001-02" # Webcam
  ];

  # KDE
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.autoNumlock = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    plasma-browser-integration
    ark
    elisa
    gwenview
    okular
    kate
    ktexteditor
    spectacle
    ffmpegthumbs
    krdp
  ];

  # Auto Login
  services.displayManager.autoLogin.enable = true;
  services.displayManager.autoLogin.user = "ggg";
  services.displayManager.sddm.autoLogin.relogin = true;

  # Enable NetworkManager
  networking.networkmanager.enable = true;
}
