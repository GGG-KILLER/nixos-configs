{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkIf mkOption types;
  inherit (lib.options) mkEnableOption;
  cfg = config.ggg.smartd;

  jq = lib.getExe pkgs.jq;
  discord = lib.getExe' pkgs.discord-sh "discord.sh";

  webhook =
    if cfg.discord.webhookUrlFile != null then
      ''"$(< ${lib.escapeShellArg (toString cfg.discord.webhookUrlFile)})"''
    else
      lib.escapeShellArg cfg.discord.webhookUrl;

  notifyScript = pkgs.writeShellScript "smartd-discord-notify.sh" ''
    # discord.sh embeds the description in JSON verbatim, so escape it (without the surrounding quotes)
    description="$(printf '%s' "$SMARTD_FULLMESSAGE" | ${jq} -Rsr 'tojson | .[1:-1]')"
    exec ${discord} \
      --webhook-url=${webhook} \
      --title "$SMARTD_FAILTYPE" \
      --author smartd \
      --description "$description" \
      --footer "on $SMARTD_DEVICE" \
      --timestamp
  '';
in
{
  options.ggg.smartd = {
    enable = mkEnableOption "smartd with Discord notifications";

    discord = {
      webhookUrl = mkOption {
        type = with types; nullOr str;
        default = null;
        description = "The Discord webhook URL. Ends up in the world-readable Nix store; prefer `webhookUrlFile` for real secrets.";
      };
      webhookUrlFile = mkOption {
        type = with types; nullOr path;
        default = null;
        example = "/run/agenix/smartd-webhook";
        description = "Path to a file (read at runtime, e.g. an agenix secret) containing the Discord webhook URL.";
      };
    };

    extraMonitorOptions = mkOption {
      type = types.str;
      default = "";
      example = "-n standby,q";
      description = "Extra smartd directives appended to the default monitoring options.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = (cfg.discord.webhookUrl != null) != (cfg.discord.webhookUrlFile != null);
        message = "Exactly one of ggg.smartd.discord.webhookUrl and ggg.smartd.discord.webhookUrlFile must be set.";
      }
    ];

    services.smartd = {
      enable = true;

      notifications.mail.enable = false;
      notifications.wall.enable = false;
      notifications.x11.enable = false;

      # Alerts for the default attributes with -a
      # Runs the following tests with -s:
      #   Offline self-test midnight, 6 AM, 12 PM and 6 PM every day
      #   Short self-test 2 AM every day (gets skipped on long test days)
      #   Long self-test 1 AM every saturday
      # Disables emailing with -m <nomailer>
      # Runs a custom script for notifications with -M exec
      defaults.monitored = "-a ${
        lib.optionalString (cfg.extraMonitorOptions != "") "${cfg.extraMonitorOptions} "
      }-s (O/../.././(00|06|12|18)|S/../.././02|L/../../6/01) -m <nomailer> -M exec ${notifyScript}";
    };
  };
}
