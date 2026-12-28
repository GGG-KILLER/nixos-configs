{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkIf;
  inherit (lib.options) mkEnableOption;
  cfg = config.ggg.nix-ld;
in
{
  options.ggg.nix-ld.enable = mkEnableOption "nix-ld with the libraries needed by .NET AOT and GUI binaries";

  config = mkIf cfg.enable {
    # Giving up on 100% pure nix, I want .NET AOT
    programs.nix-ld.enable = true;
    programs.nix-ld.libraries = with pkgs; [
      glibc # libdl
      gtk3 # libglib-2.0.so.0 libgobject-2.0.so.0 libgtk-3.so.0 libgdk-3.so.0
      libGL # libGL.so.1
      libice # libICE.so.6
      libsm # libSM.so.6
      libx11 # libX11 libX11.so.6
      libxcursor # libXcursor.so.1
      libxi # libXi.so.6
      libxrandr # libXrandr.so.2
      fontconfig # libfontconfig.so.1
    ];
  };
}
