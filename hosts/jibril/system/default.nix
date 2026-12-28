{ ... }:
{
  imports = [
    ./services
    ./networking.nix
    ./power-saving.nix
    ./virtualisation.nix
    ./luks.nix
  ];
}
