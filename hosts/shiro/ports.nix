# Fixed ports of this server. Dynamic ports are declared by each service
# through `ggg.portRegistry.dynamic` (see modules/server/ports.nix).
{
  ggg.portRegistry.fixed = {
    caddy-http = 80;
    caddy-https = 443;

    # RESERVED: Games (60000-60999)

    # NOTE: Jibril depend on these and it doesn't have access to this port list.
    prometheus-lm-sensors-exporter = 61001;
    prometheus-node-exporter = 61002;
    prometheus-smartmontools-exporter = 61003;
    prometheus-zfs-exporter = 61004;
    prometheus-qbittorrent-exporter = 61005;
  };
}
