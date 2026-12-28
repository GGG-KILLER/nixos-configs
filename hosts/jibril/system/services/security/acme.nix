{
  lib,
  pkgs,
  config,
  ...
}:
{
  # ACME Settings
  security.acme = lib.mkForce {
    acceptTerms = true; # kinda pointless since we never use upstream
    defaults = {
      server = "https://ca.lan/acme/home/directory";
      renewInterval = "hourly";
      renewJitter = "30m";
    };
  };

  # Secrets
  age.secrets."intermediate.key" = {
    file = ../../../../../secrets/jibril/ca/intermediate.key.age;
    owner = config.services.caddy.user;
    group = config.services.caddy.group;
  };

  # Configure CA
  services.caddy.globalConfig = ''
    pki {
      ca home {
        name "Home.Lan CA"

        root {
          format pem_file
          cert ${config.ggg.home-pki.root-certificate}
        }

        intermediate {
          format pem_file
          cert ${config.ggg.home-pki.intermediate-certificate}
          key ${config.age.secrets."intermediate.key".path}
        }
      }
    }

    # Use home CA
    cert_issuer internal {
      ca home
    }
  '';

  # Configure the ACME Server
  services.caddy.virtualHosts."ca.lan".extraConfig = ''
    # Allow people to download the root and intermediate certificates
    root ${
      pkgs.runCommand "ca-static-files"
        {
          nativeBuildInputs = [ pkgs.openssl ];

          rootCert = config.ggg.home-pki.root-certificate;
          intermediateCert = config.ggg.home-pki.intermediate-certificate;
        }
        ''
          mkdir $out

          # PEM files for Unix
          cp "$rootCert" "$out"/root.pem
          cp "$intermediateCert" "$out"/intermediate.pem

          # CER files (DER-encoded) for Windows MMC
          openssl x509 -in "$rootCert" -outform DER -out "$out"/root.cer
          openssl x509 -in "$intermediateCert" -outform DER -out "$out"/intermediate.cer

          # CRT files (PEM-encoded) for Linux trust stores
          openssl x509 -in "$rootCert" -outform PEM -out "$out"/root.crt
          openssl x509 -in "$intermediateCert" -outform PEM -out "$out"/intermediate.crt

          # DER files
          openssl x509 -in "$rootCert" -outform DER -out "$out"/root.der
          openssl x509 -in "$intermediateCert" -outform DER -out "$out"/intermediate.der
        ''
    }

    # Force file downloads
    @certs path *.pem *.cer *.crt *.der
    header @certs Content-Disposition "attachment"

    file_server {
      pass_thru
    }

    # Handle ACME for rest
    acme_server {
      ca home
      lifetime 36h
      resolvers ${config.home.addrs.router}
    }
  '';

  # Wait for Caddy to order/renew ACME certs
  systemd.services = (
    lib.flip lib.mapAttrs' config.security.acme.certs (
      name: _: {
        name = "acme-order-renew-${name}";
        value = {
          wants = [ "caddy.service" ];
          after = [ "caddy.service" ];
        };
      }
    )
  );
}
