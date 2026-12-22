{ config, ... }:
{
  services.prometheus.scrapeConfigs = [
    {
      job_name = "qbittorrent";
      static_configs = [
        {
          targets = [ "shiro.lan:61005" ];
          labels = {
            instance = "shiro";
          };
        }
      ];
      inherit (config.my.constants.prometheus) scrape_interval;
    }
  ];
}
