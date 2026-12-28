# Puts the whole host behind the Mullvad WireGuard tunnel.
#
# Full-tunnel egress with a kill switch: everything leaves through `wg-mullvad`
# except traffic to ourselves and to the LAN. The physical `enp6s0` link keeps the
# LAN default route so wg-quick can reach the Mullvad endpoint underneath the tunnel.
{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) getExe getExe';
  secrets = config.my.secrets.vpn.mullvad;
  primary = lib.head secrets.servers;

  wg-interface = "wg-mullvad";

  iptables = getExe' pkgs.iptables "iptables";
  wg = getExe pkgs.wireguard-tools;
  resolvectl = getExe' pkgs.systemd "resolvectl";
  ip = getExe' pkgs.iproute2 "ip";

  # Unprivileged user the failover watchdog uses to send the "all servers down" alert. It is the
  # only identity allowed to bypass the tunnel (see the kill switch), because the alert can't go
  # through a tunnel that is down.
  notifyUid = 850;
  # While every server stays unreachable, repeat the alert this often.
  alertRepeatMinutes = 30;
  # How long the tunnel interface may be missing (wg-quick restarting itself) before alerting.
  downGraceMinutes = 10;
in
{
  networking.wg-quick.interfaces.${wg-interface} = {
    address = [ secrets.address ];
    # Sets the tunnel link as the default (`~.`) DNS route in systemd-resolved.
    dns = [ secrets.dns ];
    privateKeyFile = config.age.secrets."mullvad-privkey".path;

    # Kill switch: drop anything that would leave via a non-VPN path, except the
    # tunnel's own encrypted packets, traffic to ourselves, and traffic to the LAN.
    postUp = ''
      # wg-quick doesn't abort when a hook line fails, so do it ourselves: a half-installed kill
      # switch must fail the unit instead of looking healthy.
      set -e

      # Clear leftovers of a previous failed run so starting is idempotent.
      while ${iptables} -D OUTPUT -j ${wg-interface}-killswitch 2>/dev/null; do :; done
      ${iptables} -F ${wg-interface}-killswitch 2>/dev/null || true
      ${iptables} -X ${wg-interface}-killswitch 2>/dev/null || true
      ${ip} rule del uidrange ${toString notifyUid}-${toString notifyUid} lookup main pref 100 2>/dev/null || true

      ${iptables} -N ${wg-interface}-killswitch
      # WireGuard's own packets carry the interface fwmark and must reach the endpoint.
      ${iptables} -A ${wg-interface}-killswitch -m mark --mark $(${wg} show ${wg-interface} fwmark) -j RETURN
      # Allow traffic to our own addresses and to the LAN (SSH/Caddy/monitoring replies, router DNS).
      ${iptables} -A ${wg-interface}-killswitch -m addrtype --dst-type LOCAL -j RETURN
      ${iptables} -A ${wg-interface}-killswitch -d 10.0.0.0/8 -j RETURN
      # Allow traffic to Docker's bridge networks (host <-> container, e.g. docker-proxy's
      # backend connections for published ports). Never leaves the box, so no tunnel leak.
      ${iptables} -A ${wg-interface}-killswitch -d 172.16.0.0/12 -j RETURN
      # The outage alert user may talk to the internet directly, and its lookups skip the tunnel
      # routing table (wg-quick's catch-all rule) so they use the LAN default route.
      ${iptables} -A ${wg-interface}-killswitch -m owner --uid-owner ${toString notifyUid} -j RETURN
      ${ip} rule add uidrange ${toString notifyUid}-${toString notifyUid} lookup main pref 100
      # Everything else may only leave through the tunnel.
      ${iptables} -A ${wg-interface}-killswitch ! -o ${wg-interface} -j REJECT
      ${iptables} -I OUTPUT -j ${wg-interface}-killswitch
    '';
    preDown = ''
      ${ip} rule del uidrange ${toString notifyUid}-${toString notifyUid} lookup main pref 100
      ${iptables} -D OUTPUT -j ${wg-interface}-killswitch
      ${iptables} -F ${wg-interface}-killswitch
      ${iptables} -X ${wg-interface}-killswitch
    '';

    peers = [
      {
        inherit (primary) endpoint publicKey;
        allowedIPs = [ "0.0.0.0/0" ];
        # Keeps the tunnel (and NAT mapping) alive while idle.
        persistentKeepalive = 25;
      }
    ];
  };

  # wg-quick aborts (and removes the interface) if anything in its setup fails, e.g. resolved not
  # being up yet for the `dns` option at boot, or a stale kill switch chain. Keep retrying so a
  # transient failure heals itself instead of leaving the host without a tunnel.
  systemd.services."wg-quick-${wg-interface}" = {
    startLimitIntervalSec = 0;
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };

  # Failover: WireGuard is connectionless, so a dead server fails silently (no handshake, no
  # error). The watchdog pings a few public hosts through the tunnel and, if that fails, swaps the peer at
  # runtime with `wg set`, trying the servers in priority order. Address, DNS, routes and the kill switch (fwmark
  # based) are identical for all servers, so nothing else needs to change.
  users.groups.vpn-notify.gid = notifyUid;
  users.users.vpn-notify = {
    isSystemUser = true;
    uid = notifyUid;
    group = "vpn-notify";
  };

  systemd.services.mullvad-failover = {
    description = "Fail over to another Mullvad server if the tunnel stops working";
    after = [ "wg-quick-${wg-interface}.service" ];
    path = [
      pkgs.wireguard-tools
      pkgs.coreutils
      pkgs.iputils
      pkgs.iproute2
      pkgs.curl
      pkgs.dnsutils
      pkgs.gnugrep
      pkgs.util-linux
      pkgs.bash
      pkgs.systemd
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      iface=${wg-interface}
      # Independent of Mullvad and of each other; the tunnel counts as up if any answers.
      probes=(1.1.1.1 9.9.9.9 8.8.8.8)
      wait=15        # seconds to wait for connectivity after switching

      export webhook=${config.my.secrets.discord.webhook}  # exported for the bash -c below
      repeat_minutes=${toString alertRepeatMinutes}
      grace_minutes=${toString downGraceMinutes}
      flag=/run/mullvad-failover.alerted  # exists while an outage alert is outstanding
      down=/run/mullvad-failover.down-since  # exists while the interface is missing

      post() { # post <curl args...> -- sends a Discord message with $message
        curl -sS -m 15 -H 'Content-Type: application/json' \
          -d "{\"content\": \"$message\"}" "$@" "$webhook" >/dev/null
      }
      # The tunnel is down, so the alert has to bypass it: resolve through the LAN router (the
      # tunnel's DNS is unreachable) and send as the one user the kill switch exempts.
      notify_direct() {
        addr=$(dig +short +time=3 +tries=1 @${config.home.addrs.router} discord.com A | grep -m1 -E '^[0-9.]+$') || return 1
        message=$1 setpriv --reuid=${toString notifyUid} --regid=${toString notifyUid} --clear-groups \
          bash -c "$(declare -f post); post --resolve discord.com:443:$addr"
      }
      recovered() {
        [ -f "$flag" ] || return 0
        message="✅ shiro: Mullvad VPN is reachable again" post || true
        rm -f "$flag"
      }

      # Alert about an outage ($1 describes it), repeating every $repeat_minutes while it lasts.
      # The flag holds when the outage began; its mtime is when we last alerted.
      alert() {
        now=$(date +%s)
        if [ -f "$flag" ]; then
          read -r since <"$flag"
          [ $(( now - $(stat -c %Y "$flag") )) -ge $(( repeat_minutes * 60 )) ] || return 0
          text="🚨 shiro: $1 (still unresolved after $(( (now - since) / 60 )) minutes)"
        else
          since=$now
          text="🚨 shiro: $1"
        fi
        if notify_direct "$text"; then
          echo "$since" >"$flag"
        else
          echo "failed to send the Discord alert" >&2
        fi
      }

      # A missing interface is normal for a moment while wg-quick restarts itself, so only
      # treat it as an outage once it has been gone for the grace period.
      if ! ip link show "$iface" >/dev/null 2>&1; then
        now=$(date +%s)
        [ -f "$down" ] || echo "$now" >"$down"
        read -r down_since <"$down"
        [ $(( now - down_since )) -ge $(( grace_minutes * 60 )) ] || exit 0
        state=$(systemctl show -p ActiveState -p SubState --value wg-quick-$iface.service | paste -sd/)
        echo "$iface has been missing for over $grace_minutes minutes (wg-quick-$iface: $state)" >&2
        alert "the $iface tunnel interface is missing (wg-quick-$iface: $state)."
        exit 1
      fi
      rm -f "$down"

      # Binding to the interface forces the probe through the tunnel regardless of routing.
      connected() {
        for probe in "''${probes[@]}"; do
          ping -I "$iface" -c1 -W3 "$probe" >/dev/null 2>&1 && return 0
        done
        return 1
      }
      # Retries for up to $wait seconds (each failed round already takes up to ~9s).
      wait_connected() {
        end=$(( $(date +%s) + wait ))
        while [ "$(date +%s)" -lt "$end" ]; do
          connected && return 0
          sleep 1
        done
        return 1
      }

      if connected; then
        recovered
        exit 0
      fi

      current=$(wg show "$iface" peers | head -n1)
      echo "cannot reach any of ''${probes[*]} through $current, failing over"

      servers=(
        ${lib.concatMapStringsSep "\n        " (
          s: "\"${s.name} ${s.endpoint} ${s.publicKey}\""
        ) secrets.servers}
      )

      # Start after the current server and wrap around.
      start=0
      for i in "''${!servers[@]}"; do
        read -r _ _ key <<<"''${servers[$i]}"
        [ "$key" = "$current" ] && start=$(( i + 1 ))
      done

      for n in $(seq 0 $(( ''${#servers[@]} - 1 ))); do
        read -r name endpoint key <<<"''${servers[$(( (start + n) % ''${#servers[@]} ))]}"
        [ "$key" = "$current" ] && continue
        echo "trying $name ($endpoint)"
        wg set "$iface" peer "$key" endpoint "$endpoint" allowed-ips 0.0.0.0/0 persistent-keepalive 25
        wg set "$iface" peer "$current" remove
        current=$key
        if wait_connected; then
          echo "connected to $name"
          recovered
          exit 0
        fi
      done

      echo "no Mullvad server is reachable" >&2
      alert "none of the ''${#servers[@]} Mullvad servers are reachable. The kill switch is blocking all traffic."
      exit 1
    '';
  };
  systemd.timers.mullvad-failover = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitInactiveSec = "30s";
    };
  };

  # Split DNS: `*.lan` is resolved by the LAN router, everything else goes through the
  # tunnel's DNS (set by wg-quick above). Keeps `.lan` resolving even when the VPN is down.
  systemd.services.lan-split-dns = {
    description = "Route .lan DNS queries to the LAN router";
    after = [
      "network-online.target"
      "systemd-resolved.service"
    ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${resolvectl} dns    enp6s0 ${config.home.addrs.router}
      ${resolvectl} domain enp6s0 '~lan'
    '';
  };
}
