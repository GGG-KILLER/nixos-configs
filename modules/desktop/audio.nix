{ lib, config, ... }:
let
  inherit (lib) mkIf mkOption types;
  inherit (lib.options) mkEnableOption;
  cfg = config.ggg.audio;
in
{
  options.ggg.audio = {
    enable = mkEnableOption "the pre-configured PipeWire/WirePlumber audio stack";

    quantum = mkOption {
      type = with types; nullOr int;
      default = null;
      description = ''
        Forces the PipeWire clock quantum to this value (both default and minimum). Fixes audio
        crackling during high CPU load when games negotiate the quantum down.
      '';
    };

    disabledDevices = mkOption {
      type = with types; listOf str;
      default = [ ];
      example = [ "alsa_card.pci-0000_08_00.4" ];
      description = ''
        `device.name`s of ALSA cards to disable (find them with `wpctl status` / `wpctl inspect <id>`).
      '';
    };
  };

  config = mkIf cfg.enable {
    # rtkit is optional but recommended
    security.rtkit.enable = true;

    services.pulseaudio.enable = false;

    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;

      extraConfig.pipewire = mkIf (cfg.quantum != null) {
        "99-quantum"."context.properties" = {
          "default.clock.quantum" = cfg.quantum;
          # don't let games negotiate down (which is what causes the crackling)
          "default.clock.min-quantum" = cfg.quantum;
        };
      };

      wireplumber = {
        enable = true;
        extraConfig = {
          "99-fix-bad-headset"."monitor.alsa.rules" = [
            {
              matches = [ { "device.name" = "alsa_card.usb-C-Media_Electronics_Inc._USB_Audio_Device-00"; } ];
              actions.update-props = {
                "api.alsa.ignore-dB" = true;
                "api.alsa.volume" = "ignore";
                "api.alsa.volume-limit" = 0.01;
              };
            }
          ];
        }
        // lib.optionalAttrs (cfg.disabledDevices != [ ]) {
          "51-disable-devices"."monitor.alsa.rules" = map (name: {
            matches = [ { "device.name" = name; } ];
            actions.update-props."device.disabled" = true;
          }) cfg.disabledDevices;
        };
      };
    };
  };
}
