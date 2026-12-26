{
  config,
  lib,
  pkgs,
  ...
}:
{
  services.restic.backups.filesystem =
    let
      btrfs = lib.getExe pkgs.btrfs-progs;
      # Read-only snapshot of the /home/ggg subvolume, so the backup is consistent
      baseHomeDir = "/home/.restic-backup";
    in
    rec {
      initialize = true; # creates the repo on first run
      # Own repository (own password) inside the shared bucket
      repository = "rclone:b2:ggg-restic/steph";
      environmentFile = config.age.secrets."backup.env".path;
      passwordFile = config.age.secrets."backup.key".path;
      rcloneConfig = {
        type = "b2";
        hard_delete = true;
      };

      progressFps = 5;
      backupPrepareCommand = ''
        ${backupCleanupCommand}
        ${btrfs} subvolume snapshot -r /home/ggg ${baseHomeDir} && echo "[backupPrepareCommand] Home snapshot created"
      '';
      backupCleanupCommand = ''
        if [ -e ${baseHomeDir} ]; then
          ${btrfs} subvolume delete ${baseHomeDir} && echo "[backupCleanupCommand] Home snapshot deleted"
        fi
      '';
      paths = [
        baseHomeDir
        # Host identity (agenix decryption key); lets a rebuilt steph keep its secrets
        "/etc/ssh"
        # Wi-Fi connections and their saved passwords
        "/etc/NetworkManager/system-connections"
        # Bluetooth device pairings
        "/var/lib/bluetooth"
      ];
      extraBackupArgs = [
        "--compression max"
        "--tag files"
        "--exclude-file=${pkgs.writeText "restic-excludes.txt" ''
          ${baseHomeDir}/.aspnet
          ${baseHomeDir}/.cache
          ${baseHomeDir}/.cargo
          ${baseHomeDir}/.compose-cache
          ${baseHomeDir}/.config/chromium
          ${baseHomeDir}/.config/Code
          ${baseHomeDir}/.config/discordcanary
          ${baseHomeDir}/.config/ftb-app
          ${baseHomeDir}/.config/Google
          ${baseHomeDir}/.config/google-chrome
          ${baseHomeDir}/.config/mockoon
          ${baseHomeDir}/.config/MongoDB Compass
          ${baseHomeDir}/.config/Screeps
          ${baseHomeDir}/.config/JetBrains
          ${baseHomeDir}/.config/Mullvad VPN
          ${baseHomeDir}/.config/obs-studio
          !${baseHomeDir}/.config/obs-studio/basic
          !${baseHomeDir}/.config/obs-studio/global.ini
          ${baseHomeDir}/.config/OpenTabletDriver
          ${baseHomeDir}/.config/r2modman
          ${baseHomeDir}/.config/r2modmanPlus-local
          ${baseHomeDir}/.dir_colors
          ${baseHomeDir}/.docker
          ${baseHomeDir}/.dotnet
          ${baseHomeDir}/.factorio
          !${baseHomeDir}/.factorio/saves
          ${baseHomeDir}/.ftb
          ${baseHomeDir}/.gephi
          ${baseHomeDir}/.ghidra
          ${baseHomeDir}/.gk
          ${baseHomeDir}/.irpf
          ${baseHomeDir}/.java
          ${baseHomeDir}/.mongodb
          ${baseHomeDir}/.mono
          ${baseHomeDir}/.mozilla
          ${baseHomeDir}/.nix-*
          ${baseHomeDir}/.npm
          ${baseHomeDir}/.nuget
          ${baseHomeDir}/.nuxtrc
          ${baseHomeDir}/.nv
          ${baseHomeDir}/.pcsc10
          ${baseHomeDir}/.rfb
          ${baseHomeDir}/.ServiceHub
          ${baseHomeDir}/.templateengine
          ${baseHomeDir}/.var/app
          ${baseHomeDir}/.vscode
          ${baseHomeDir}/.wine
          ${baseHomeDir}/.xca
          ${baseHomeDir}/.yarn
          ${baseHomeDir}/.zshenv
          ${baseHomeDir}/.zshrc
          ${baseHomeDir}/Downloads
          ${baseHomeDir}/Git
          ${baseHomeDir}/MC
          !${baseHomeDir}/MC/**/backups
          !${baseHomeDir}/MC/**/config
          !${baseHomeDir}/MC/**/instance.cfg
          !${baseHomeDir}/MC/**/instance.json
          !${baseHomeDir}/MC/**/mmc-pack.json
          !${baseHomeDir}/MC/**/saves
          ${baseHomeDir}/.local/share/Steam/steamapps/common
          ${baseHomeDir}/.local/share/Steam/steamapps/shadercache
          ${baseHomeDir}/.local/share/Steam/steamapps/downloading
          ${baseHomeDir}/.local/share/Steam/steamapps/temp
          ${baseHomeDir}/.local/share/Steam/appcache
          ${baseHomeDir}/.local/share/Steam/config/htmlcache
          ${baseHomeDir}/.local/share/Steam/logs
          ${baseHomeDir}/.local/share/Steam/compatibilitytools.d
          ${baseHomeDir}/.local/share/Steam/steamrt64
          ${baseHomeDir}/.local/share/Steam/ubuntu12_32
          ${baseHomeDir}/.local/share/Steam/ubuntu12_64
          ${baseHomeDir}/.local/share/Steam/package
          ${baseHomeDir}/.local/share/baloo
          ${baseHomeDir}/.local/share/gowin-eda-edu
          ${baseHomeDir}/.local/share/JetBrains
          ${baseHomeDir}/.local/share/lutris/runtime
          ${baseHomeDir}/.local/share/NuGet
          ${baseHomeDir}/.local/share/lutris/runners
          ${baseHomeDir}/.local/share/Trash
          ${baseHomeDir}/.local/share/umu
          ${baseHomeDir}/.local/share/waydroid
          ${baseHomeDir}/Music/Liked Music
          ${baseHomeDir}/Pictures/Wallpapers
          ${baseHomeDir}/Documents/AI
          ${baseHomeDir}/Documents/lmms
          ${baseHomeDir}/Zomboid
          !${baseHomeDir}/Zomboid/Saves
        ''}"
      ];

      # Retention: applied (forget + prune) after each backup
      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 4"
        "--keep-monthly 3"
      ];

      timerConfig = {
        Persistent = true;
        OnCalendar = "20:00";
      };
    };
}
