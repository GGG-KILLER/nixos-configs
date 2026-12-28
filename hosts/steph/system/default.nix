{
  pkgs,
  options,
  config,
  ...
}:
{
  imports = [
    ./desktop
    ./services
    ./boot.nix
    ./firejail.nix
    ./hardening.nix
    ./kernel.nix
    ./programs.nix
    ./yubikey.nix
  ];

  # SSH Agent
  programs.ssh.startAgent = true;
  systemd.user.services.ssh-agent-setup = {
    inherit (config.systemd.user.services.ssh-agent) unitConfig wantedBy;
    bindsTo = [
      "ssh-agent.service"
    ];
    environment.SSH_AUTH_SOCK = "%t/ssh-agent";
    path = [
      options.programs.ssh.package.value
    ];
    script = "${options.programs.ssh.package.value}/bin/ssh-add";
    serviceConfig = {
      CapabilityBoundingSet = "";
      LockPersonality = true;
      NoNewPrivileges = true;
      ProtectClock = true;
      ProtectHostname = true;
      PrivateNetwork = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      RestrictAddressFamilies = "AF_UNIX";
      RestrictNamespaces = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = "~@clock @cpu-emulation @debug @module @mount @obsolete @privileged @raw-io @reboot @resources @swap";
      UMask = "0777";
    };
  };
}
