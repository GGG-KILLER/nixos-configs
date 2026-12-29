{
  description = "GGG NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-crypt-agessh = {
      url = "github:GGG-KILLER/git-crypt-agessh";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stackpkgs = {
      url = "github:ryze312/stackpkgs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix4vscode = {
      url = "github:nix-community/nix4vscode";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs-wayland = {
      url = "github:nix-community/nixpkgs-wayland";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pog = {
      url = "github:jpetrucciani/pog";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    gowin-eda = {
      url = "github:Blue-Berry/gowin-eda.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # TODO: re-enable when NVIDIA fixes gamescope support for 4K HDR
    # jovian = {
    #   url = "github:Jovian-Experiments/Jovian-NixOS";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      ...
    }@inputs:
    let
      inherit (nixpkgs) lib;

      system = "x86_64-linux";
      mkConfig =
        file:
        lib.nixosSystem rec {
          specialArgs = {
            inherit self system inputs;
            liveCd = lib.path.hasPrefix ./media file;
          };

          modules = [
            (
              { ... }:
              {
                nixpkgs.overlays = [ inputs.pog.overlays.default ];
              }
            )
            disko.nixosModules.disko
            ./common
            file
            inputs.agenix.nixosModules.default
            inputs.home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = specialArgs;
            }
          ];
        };
    in
    {
      nixosConfigurations = {
        sora = mkConfig ./hosts/sora/configuration.nix;
        steph = mkConfig ./hosts/steph/configuration.nix;
        shiro = mkConfig ./hosts/shiro/configuration.nix;
        jibril = mkConfig ./hosts/jibril/configuration.nix;
        live-cd-plasma6 = mkConfig ./media/live-cd-plasma6.nix;
        live-cd-minimal = mkConfig ./media/live-cd-minimal.nix;
      };

      nixosModules.oci-containers-networks = import ./modules/oci-containers/networks.nix;
      nixosModules.angrr = import ./modules/angrr.nix;
      nixosModules.audio = import ./modules/desktop/audio.nix;
      nixosModules.base-profile = import ./modules/base/profile.nix;
      nixosModules.caddy = import ./modules/caddy.nix;
      nixosModules.common-programs = import ./modules/common/common-programs.nix;
      nixosModules.desktop-profile = import ./modules/desktop/profile.nix;
      nixosModules.dns-cache = import ./modules/dns-cache.nix;
      nixosModules.fonts = import ./modules/desktop/fonts.nix;
      nixosModules.groups = import ./modules/common/groups.nix;
      nixosModules.hm-cleanup = import ./modules/common/hm-cleanup.nix;
      nixosModules.home-network-addrs = import ./modules/home/network-addrs.nix;
      nixosModules.home-pki = import ./modules/home-pki;
      nixosModules.i18n = import ./modules/common/i18n.nix;
      nixosModules.iperf3 = import ./modules/iperf3.nix;
      nixosModules.nix-ld = import ./modules/desktop/nix-ld.nix;
      nixosModules.nix-settings = import ./modules/common/nix-settings.nix;
      nixosModules.nixpkgs-wayland = import ./modules/desktop/nixpkgs-wayland.nix;
      nixosModules.restic = import ./modules/restic.nix;
      nixosModules.server-ports = import ./modules/server/ports.nix;
      nixosModules.server-profile = import ./modules/server/profile.nix;
      nixosModules.server-services = import ./modules/server/services;
      nixosModules.smartd = import ./modules/smartd.nix;
      nixosModules.sudo-rs = import ./modules/common/sudo-rs.nix;
      nixosModules.users-service-users = import ./modules/common/users/service-users.nix;
      nixosModules.users-ggg = import ./modules/common/users/ggg.nix;
      nixosModules.xbox-controller = import ./modules/xbox-controller.nix;
      nixosModules.zsh = import ./modules/common/zsh.nix;

      packages =
        let
          forAllSystems =
            function:
            lib.genAttrs
              [
                "x86_64-linux"
                "aarch64-linux"
                "aarch64-darwin"
              ]
              (
                system:
                function (
                  import nixpkgs {
                    inherit system;
                    config.allowUnfree = true;
                    overlays = [
                      inputs.pog.overlays.default
                      (
                        final: prev:
                        prev.lib.packagesFromDirectoryRecursive {
                          inherit (final) callPackage;
                          directory = ./lib;
                        }
                      )
                    ];
                  }
                )
              );
        in
        forAllSystems (
          pkgs:
          let
            packages = pkgs.lib.packagesFromDirectoryRecursive {
              inherit (pkgs) callPackage newScope;
              directory = ./packages;
            };
          in
          packages
          // {
            ggg-all-systems = pkgs.linkFarm "all-systems" {
              jibril = self.nixosConfigurations.jibril.config.system.build.toplevel;
              shiro = self.nixosConfigurations.shiro.config.system.build.toplevel;
              sora = self.nixosConfigurations.sora.config.system.build.toplevel;
              steph = self.nixosConfigurations.steph.config.system.build.toplevel;
            };
          }
        );
    };
}
