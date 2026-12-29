{
  config,
  lib,
  pkgs,
  ...
}:
{
  # The repository is shared with jibril, whose `prune` job applies the retention policy to
  # every host's snapshots. Pruning from here too would fight over the repository lock.
  ggg.restic.retentionHandledBy.filesystem = "the prune job on jibril (shared repository)";

  services.restic.backups.filesystem = {
    initialize = false;
    repository = "rclone:b2:ggg-restic";
    rcloneConfig = {
      type = "b2";
      hard_delete = true;
    };
    environmentFile = config.age.secrets."backup.env".path;
    passwordFile = config.age.secrets."backup.key".path;

    progressFps = 5;
    paths = [
      "/var/lib/jackett"
      "/var/lib/jellyfin"
      "/var/lib/qBittorrent"
      "/var/lib/sonarr"
    ]
    ++ lib.optionals (!config.cost-saving.enable || !config.cost-saving.disable-hdds) [
      "/storage/etc"
      "/storage/h"
      "/storage/series"
    ];
    extraBackupArgs = [
      "--compression max"
      "--tag files"
      "--exclude-file=${pkgs.writeText "restic-excludes.txt" ''
        *.log
        *.pid
        ${lib.optionalString (!config.cost-saving.enable || !config.cost-saving.disable-hdds) ''
          /storage/etc/Reading Material/Gentoomen Library
          /storage/etc/School/FMU
          /storage/etc/Tools
          /storage/h
          /storage/series
          !/storage/h/G
          !/storage/h/Others
          !/storage/h/Patreon
        ''}
        /var/lib/jackett/*.txt
        /var/lib/jackett/DataProtection
        /var/lib/jackett/Jackett/*.txt
        /var/lib/jackett/Jackett/DataProtection
        /var/lib/jellyfin/data/keyframes
        /var/lib/jellyfin/data/ScheduledTasks
        /var/lib/jellyfin/data/subtitles
        /var/lib/jellyfin/log
        /var/lib/jellyfin/metadata
        /var/lib/jellyfin/plugins/configurations/*/cache
        /var/lib/jellyfin/transcodes
        /var/lib/jellyfin/var-cache
        /var/lib/qBittorrent/qBittorrent/data/GeoDB
        /var/lib/qBittorrent/qBittorrent/data/logs
        /var/lib/sonarr/asp
        /var/lib/sonarr/logs
        /var/lib/sonarr/MediaCover
        /var/lib/sonarr/sonarr/MediaCover
        /var/lib/sonarr/Sentry
      ''}"
    ];

    timerConfig = {
      Persistent = true;
      OnCalendar = "20:00";
    };
  };

  systemd.services.restic-backups-filesystem =
    lib.mkIf (!config.cost-saving.enable || !config.cost-saving.disable-hdds)
      {
        after = [
          "storage-etc.mount"
          "storage-h.mount"
          "storage-series.mount"
        ];
        requires = [
          "storage-etc.mount"
          "storage-h.mount"
          "storage-series.mount"
        ];
      };
}
