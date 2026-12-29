# Guard rails for every backup job on the machine: each restic job must have a retention policy
# and every backup-related unit sends a Discord notification when it fails.
{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib)
    any
    attrNames
    filterAttrs
    mapAttrs'
    mkIf
    mkMerge
    mkOption
    nameValuePair
    types
    ;
  inherit (lib.options) mkEnableOption;
  cfg = config.ggg.restic;

  backups = config.services.restic.backups;

  webhook =
    if cfg.discord.webhookUrlFile != null then
      ''"$(< ${lib.escapeShellArg (toString cfg.discord.webhookUrlFile)})"''
    else
      lib.escapeShellArg cfg.discord.webhookUrl;

  notifyScript = pkgs.writeShellScript "backup-failure-notify" ''
    unit="$1"
    journalctl=${lib.getExe' pkgs.systemd "journalctl"}

    # Only the failed run's log lines (the unit's own output plus systemd's messages about it),
    # JSON-escaped (without quotes) for discord.sh. Falls back to the unit's latest lines if the
    # invocation can't be determined.
    invocation="$(${lib.getExe' pkgs.systemd "systemctl"} show -p InvocationID --value "$unit")"
    if [ -n "$invocation" ]; then
      lines=("_SYSTEMD_INVOCATION_ID=$invocation" + "INVOCATION_ID=$invocation")
    else
      lines=(-u "$unit" -n 10)
    fi
    logs="$("$journalctl" "''${lines[@]}" --no-pager -o cat 2>&1 | tail -n 15 | ${lib.getExe pkgs.jq} -Rsr 'tojson | .[1:-1]')"
    exec ${lib.getExe' pkgs.discord-sh "discord.sh"} \
      --webhook-url=${webhook} \
      --title "Backup failed: $unit" \
      --author "${config.networking.hostName}" \
      --description "\`\`\`$logs\`\`\`" \
      --color 0xe74c3c \
      --timestamp
  '';

  # Units that make or maintain backups besides the restic jobs themselves.
  extraUnits =
    lib.optional config.services.postgresqlBackup.enable "postgresqlBackup"
    ++ lib.optional config.services.mysqlBackup.enable "mysql-backup";

  hasRetention =
    name: b:
    b.pruneOpts != [ ]
    || cfg.retentionHandledBy ? ${name}
    # A separate job on the same repository (e.g. a prune-only job) applies the policy.
    || any (o: o.repository == b.repository && o.pruneOpts != [ ]) (lib.attrValues backups);
in
{
  options.ggg.restic = {
    enable = mkEnableOption "retention checks and Discord failure notifications for backup jobs";

    discord = {
      webhookUrl = mkOption {
        type = with types; nullOr str;
        default = null;
        description = "The Discord webhook URL. Ends up in the world-readable Nix store; prefer `webhookUrlFile` for real secrets.";
      };
      webhookUrlFile = mkOption {
        type = with types; nullOr path;
        default = null;
        description = "Path to a file (read at runtime, e.g. an agenix secret) containing the Discord webhook URL.";
      };
    };

    retentionHandledBy = mkOption {
      type = with types; attrsOf str;
      default = { };
      example = {
        filesystem = "the prune job on jibril (shared repository)";
      };
      description = ''
        Backup jobs whose retention policy is applied somewhere else (e.g. a different machine
        pruning a shared repository), with a note on where. Jobs not listed here must either set
        `pruneOpts` or share a repository with a job that does.
      '';
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      assertions = [
        {
          assertion = (cfg.discord.webhookUrl != null) != (cfg.discord.webhookUrlFile != null);
          message = "Exactly one of ggg.restic.discord.webhookUrl and ggg.restic.discord.webhookUrlFile must be set.";
        }
        {
          assertion = (filterAttrs (n: b: !hasRetention n b) backups) == { };
          message = "These restic backups have no retention policy (set pruneOpts or ggg.restic.retentionHandledBy): ${
            toString (attrNames (filterAttrs (n: b: !hasRetention n b) backups))
          }";
        }
      ];

      systemd.services = mkMerge [
        {
          "ggg-backup-failure@" = {
            description = "Notify about the failure of %i";
            serviceConfig = {
              Type = "oneshot";
              ExecStart = "${notifyScript} %i";
            };
          };
        }
        (mapAttrs' (
          name: _: nameValuePair "restic-backups-${name}" { onFailure = [ "ggg-backup-failure@%n.service" ]; }
        ) backups)
        (lib.genAttrs extraUnits (_: {
          onFailure = [ "ggg-backup-failure@%n.service" ];
        }))
      ];
    }
  ]);
}
