{
  self,
  pkgs,
  system,
  ...
}:
let
  inherit (self.packages.${system}) find-ata;
in
{
  imports = [
    ./ggg.nix
  ];

  home-manager.users.ggg = {
    home.packages = with pkgs; [
      aria2
      ffmpeg
      find-ata
      gallery-dl
      mprocs
      tmux
      yt-dlp
    ];
  };
}
