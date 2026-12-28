{ self, ... }:
{
  imports = with self.nixosModules; [
    base-profile
    audio
    fonts
    nix-ld
    nixpkgs-wayland
  ];

  ggg.audio.enable = true;
  ggg.fonts.enable = true;
  ggg.nix-ld.enable = true;
}
