{ config, ... }:
{
  ggg.smartd.enable = true;
  ggg.smartd.discord.webhookUrl = config.my.secrets.discord.webhook;
  # Don't spin up disks that are in standby just to poll SMART (lets hd-idle keep them asleep);
  # `q` suppresses the "skipped" log noise.
  ggg.smartd.extraMonitorOptions = "-n standby,q";
}
