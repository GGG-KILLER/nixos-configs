{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkIf;
  inherit (lib.options) mkEnableOption;
  cfg = config.ggg.fonts;
in
{
  options.ggg.fonts.enable = mkEnableOption "the pre-configured font set and fontconfig defaults";

  config = mkIf cfg.enable {
    fonts = {
      enableDefaultPackages = true;

      fontconfig = {
        enable = true;
        allowBitmaps = true;
        useEmbeddedBitmaps = true;
        hinting = {
          enable = true;
          style = "medium";
        };
        defaultFonts.monospace = [
          "Cascadia Code"
          "Consolas"
        ];
      };

      fontDir.enable = true;
      fontDir.decompressFonts = true;

      packages = with pkgs; [
        cascadia-code
        noto-fonts
        noto-fonts-color-emoji
        noto-fonts-cjk-sans
        noto-fonts-cjk-serif
        noto-fonts-emoji-blob-bin
        unifont
        corefonts
        vista-fonts
        vista-fonts-cht
        vista-fonts-chs
        source-sans-pro
        source-code-pro
      ];
    };
  };
}
