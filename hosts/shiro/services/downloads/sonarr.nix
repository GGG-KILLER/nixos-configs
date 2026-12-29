{ lib, config, ... }:
{
  config = lib.mkIf (!config.cost-saving.enable || !config.cost-saving.disable-downloaders) {
    ggg.portRegistry.dynamic = [
      "sonarr"
      "jackett"
    ];

    services.sonarr.enable = true;
    services.sonarr.user = "downloader";
    services.sonarr.group = "data-members";
    services.sonarr.dataDir = "/var/lib/sonarr";
    services.sonarr.settings = {
      update.mechanism = "external";
      server = {
        port = config.ggg.ports.sonarr;
        bindaddress = "127.0.0.1";
      };
      log.analyticsEnabled = false;
    };

    services.jackett.enable = true;
    services.jackett.user = "downloader";
    services.jackett.group = "data-members";
    services.jackett.dataDir = "/var/lib/jackett";
    services.jackett.port = config.ggg.ports.jackett;

    services.caddy.virtualHosts = {
      "sonarr.shiro.lan".extraConfig =
        "reverse_proxy http://127.0.0.1:${toString config.ggg.ports.sonarr}";
      "jackett.shiro.lan".extraConfig =
        "reverse_proxy http://127.0.0.1:${toString config.ggg.ports.jackett}";
    };
  };
}
