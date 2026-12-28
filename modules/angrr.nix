{ lib, config, ... }:
{
  options.ggg.angrr = {
    enable = lib.mkEnableOption "pre-configured angrr";
    schedule = lib.mkOption {
      type = lib.types.str;
      default = "03:00";
    };
  };

  config = lib.mkIf config.ggg.angrr.enable {
    # angrr only removes stale GC roots; nix-gc does the actual collecting. angrr runs right before
    # nix-gc.service (services.angrr.enableNixGcIntegration), so its retention policy alone decides
    # what is collected. No `--delete-older-than` here, since that would override the policy.
    nix.gc = {
      automatic = true;
      dates = config.ggg.angrr.schedule;
    };

    services.angrr = {
      enable = true;
      settings = {
        temporary-root-policies = {
          direnv = {
            path-regex = "/\\.direnv/";
            period = "14d";
          };
          result = {
            path-regex = "/result[^/]*$";
            period = "3d";
          };
        };
        profile-policies = {
          system = {
            profile-paths = [ "/nix/var/nix/profiles/system" ];
            keep-since = "7d";
            keep-latest-n = 2;
            keep-booted-system = true;
            keep-current-system = true;
          };
          user = {
            profile-paths = [
              # `~` at the beginning will be expanded to the home directory of each discovered user
              "~/.local/state/nix/profiles/profile"
              "/nix/var/nix/profiles/per-user/root/profile"
            ];
            keep-since = "1d";
            keep-latest-n = 1;
          };
        };
      };
    };
  };
}
