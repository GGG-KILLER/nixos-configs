{ config, ... }:
{
  ggg.smartd.enable = true;
  ggg.smartd.discord.webhookUrl = config.my.secrets.discord.webhook;
}
