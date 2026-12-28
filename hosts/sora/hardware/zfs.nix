{
  config,
  pkgs,
  ...
}:
{
  boot.zfs.package = pkgs.zfs_unstable;
  boot.zfs.forceImportRoot = true;

  # Expand all devices on boot
  services.zfs.expandOnBoot = "all";

  # Enable auto-scrub
  services.zfs.autoScrub.enable = true;
  services.zfs.autoScrub.interval = "weekly";

  # Enable auto-trim
  services.zfs.trim.enable = true;
  services.zfs.trim.interval = "daily";

  # Send ZED notifications to Discord (via its Slack-compatible webhook)
  services.zfs.zed.settings = {
    ZED_DEBUG_LOG = "/tmp/zed.debug.log";
    ZED_NOTIFY_VERBOSE = "1";
    ZED_SLACK_WEBHOOK_URL = config.my.secrets.discord.webhook + "/slack";
  };
}
