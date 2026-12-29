{
  lib,
  config,
  pkgs,
  ...
}:
{
  # Make sure the database dumps are fresh before the file backup runs.
  systemd.services.restic-backups-filesystem = {
    wants = [
      "postgresqlBackup.service"
      "mysql-backup.service"
    ];
    after = [
      "postgresqlBackup.service"
      "mysql-backup.service"
    ];
  };

  services.restic.backups =
    let
      inherit (lib) mkMerge;
      base-settings = {
        initialize = false;
        repository = "rclone:b2:ggg-restic";
        environmentFile = config.age.secrets."backup.env".path;
        passwordFile = config.age.secrets."backup.key".path;
        rcloneConfig = {
          type = "b2";
          hard_delete = true;
        };
        extraBackupArgs = [
          "--compression max"
        ];
        timerConfig.Persistent = true;
      };
    in
    {
      filesystem = mkMerge [
        base-settings
        {
          progressFps = 5;
          paths = [
            "/home"
            "/opt"
            "/root"
            "/var"
          ];
          extraBackupArgs = [
            "--tag files"
            "--exclude-file=${pkgs.writeText "restic-excludes.txt" ''
              /home/*/.cache
              /root/.cache
              /var/tmp
              /var/cache
              /var/log
              /var/lib/grafana/data/log
              /var/lib/docker
              # Immich regenerates these from the library
              /var/lib/immich/thumbs
              /var/lib/immich/encoded-video
              # Live database files are not safe to copy while running; the consistent dumps
              # under /var/backup (see postgresqlBackup/mysqlBackup) are backed up instead.
              /var/lib/pgsql-prd
              /var/lib/mysql
            ''}"
          ];
          timerConfig.OnCalendar = "20:00";
        }
      ];
      prune = mkMerge [
        base-settings
        {
          progressFps = 5;
          pruneOpts = [
            "--group-by hosts,tags"
            "--keep-daily 7"
            "--keep-weekly 4"
            "--keep-monthly 3"
          ];
          timerConfig.OnCalendar = "10:00";
        }
      ];
    };
}
