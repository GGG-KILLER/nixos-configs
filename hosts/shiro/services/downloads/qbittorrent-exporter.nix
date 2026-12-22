{
  self,
  system,
  lib,
  config,
  ...
}:
let
  caPath = "/etc/ssl/certs/home-ca-root.pem";
in
{
  config = lib.mkIf (!config.cost-saving.enable || !config.cost-saving.disable-downloaders) {
    # Exposes qBittorrent metrics for the Prometheus instance on jibril.
    # The env file must contain QBITTORRENT_API_KEY=<key> (qBittorrent >= 5.2.0).
    virtualisation.oci-containers.containers.qbittorrent-exporter = rec {
      imageFile = self.packages.${system}.docker-images."ghcr.io/martabal/qbittorrent-exporter:latest";
      image = imageFile.destNameTag;
      ports = [
        "${config.my.networking.shiro.mainAddr}:${toString config.shiro.ports.prometheus-qbittorrent-exporter}:8090"
      ];
      environment = {
        QBITTORRENT_BASE_URL = "https://qbittorrent.lan";
        CERTIFICATE_AUTHORITY_PATH = caPath;
        EXPORTER_PORT = "8090";
      };
      environmentFiles = [ config.age.secrets."qbittorrent-exporter.env".path ];
      volumes = [ "${config.ggg.home-pki.root-certificate}:${caPath}:ro" ];
      extraOptions = [
        # Reach qBittorrent's reverse proxy (Caddy) on this same host.
        "--add-host=qbittorrent.lan:${config.my.networking.shiro.mainAddr}"
        "--cap-drop=ALL"
        "--ipc=none"
      ];
    };

    systemd.services."docker-qbittorrent-exporter" = {
      after = [ "qbittorrent.service" ];
      wants = [ "qbittorrent.service" ];
    };
  };
}
