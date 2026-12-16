# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 GGG
# shellcheck shell=bash

# This file is licensed under the GNU General Public License v3.0 only (see the
# LICENSE file next to it). The rest of this repository is MIT; this script is the
# exception because it incorporates ideas and code from killfrenzy96's
# steam-linux-sandbox (GPL-3.0), https://github.com/killfrenzy96/steam-linux-sandbox,
# in particular: mounting only the paths named by Steam's STEAM_COMPAT_* variables,
# binding the Steam runtime/overlay paths under $HOME, and keeping Steam's
# LD_LIBRARY_PATH/LD_PRELOAD away from the host tools (bwrap) while restoring them
# inside the sandbox. Credit and thanks to killfrenzy96.
#
# WARNING: this script was written ENTIRELY by an LLM (Claude); the only human
# input was the initial idea. It has NOT been properly reviewed by anyone who
# understands how bwrap/bubblewrap works. Do not rely on it as a security boundary,
# and do not use it to run software you actually consider dangerous. Expect
# mistakes, gaps and breakage.
#
# sandbox-game: run (Steam) games inside a bubblewrap sandbox with a blanked $HOME.
# Run `sandbox-game --help` for options and, importantly, the caveats section
# (what is and is not isolated, and Steam-specific gotchas).
#
# Layout of this script: usage text, defaults, argument parsing, mount-list
# resolution (--mount-dir/--unmount-dir), then the bwrap argv is assembled in the
# order bwrap applies it (order matters: later mounts overlay earlier ones).
prog=sandbox-game

usage() {
  cat <<'EOF'
Usage: sandbox-game [OPTIONS] [--] COMMAND [ARGS...]

WARNING: this script was written entirely by an LLM (the only human input was the
initial idea) and has NOT been properly reviewed by someone who understands how
bwrap works. Do not trust it as a security boundary.

Runs COMMAND (usually a game) inside a bubblewrap sandbox: the system is
read-only, $HOME is blanked, and only an allow-list of directories (Steam, common
save/shader-cache locations) is exposed. The environment is forwarded as-is.

As a Steam launch option:   sandbox-game --offline -- %command%

Directories
  --mount-dir SRC[:DST]     Bind SRC read-write at DST (default: same path).
                            Relative paths are relative to $HOME. Created if missing.
                            Repeatable.
  --mount-ro-dir SRC[:DST]  Same, but read-only.
  --unmount-dir PATH        Remove PATH from the final mount list (defaults included).
                            A path outside $HOME that is not in the list is hidden
                            with an empty tmpfs instead. Repeatable.
  --no-default-dirs         Start from an empty mount list (no Steam dirs either!).
  --steam-full              Mount the whole Steam directory read-write even for Proton
                            launches (normally only the game's own paths, see Notes).
  --home DIR                Use DIR (created if missing) as a persistent private
                            $HOME instead of an empty tmpfs.

Network / IPC
  --offline                 Block the game's access to the internet and the LAN, but
                            keep full access to the host's loopback (127.0.0.1,
                            ::1), which is how it talks to the Steam client
                            (achievements, stats, overlay keep working). The game
                            gets its own network namespace with no addresses or
                            routes, and pasta forwards the host's loopback ports
                            into it, except port 53 (so a local DNS stub can't
                            reach the internet). DNS via nscd/resolved is cut too.
                            Other loopback services that reach out (local proxies,
                            VPN/Tor SOCKS, ...) stay reachable.
  --allow-dbus              Expose the session (and system) D-Bus. Off by default:
                            D-Bus access is a common sandbox escape.
  --no-audio                Do not expose PulseAudio/PipeWire sockets.
  --no-gpu                  Do not expose GPU devices (software rendering).
  --no-input                Do not expose /dev/input and /dev/hidraw* (no gamepads,
                            but also no way to snoop on keyboard/mouse events).
  --mount-dev PATH          Also expose host device PATH (e.g. /dev/video0, /dev/snd).
                            /dev is otherwise a minimal devtmpfs plus GPU, input,
                            ntsync and the host /dev/shm. Repeatable.
  --unshare-pid             Isolate the PID namespace. Only for non-Steam programs:
                            by default the game shares the host's PIDs because
                            Steamworks checks that the Steam client's PID (from
                            ~/.steam/steam.pid) exists, and otherwise fails with
                            "did not locate a running instance of Steam" and
                            may crash. (--share-pid is accepted and ignored.)

Environment
  --clean-env               Only pass an allow-list of variables (PATH, DISPLAY,
                            WAYLAND_*, XDG_*, STEAM*, PROTON_*, DXVK_*, ...).
  --keep-env PATTERN        With --clean-env, also pass variables matching the shell
                            glob PATTERN (e.g. 'MY_GAME_*'). Repeatable.
  --unset-env NAME          Remove NAME from the environment. Repeatable.

Misc
  -n, --dry-run             Print the bwrap command instead of running it.
  -v, --verbose             Print the bwrap command to stderr before running it.
  --log FILE                Append the bwrap command to FILE and send the game's
                            stdout/stderr there too (Steam hides them otherwise).
                            Steam runs in its own mount namespace with a private
                            /tmp, so use a path under $HOME (e.g. ~/game.log).
  -h, --help                Show this help.

Default read-write mounts (only those that exist, except the Steam ones which
are created): see 'DEFAULT_RW_*' in this script, or run with --dry-run.
Games that create a NEW save directory on first run, outside these, will lose
it on exit; add it with --mount-dir.

Notes and caveats
  Isolation
  - UNREVIEWED: written entirely by an LLM and never audited by someone who knows
    bwrap well. There may be holes or mistakes that this text does not list.
  - This is a bubblewrap container, not a VM: the game shares your kernel, so it
    protects files, not against kernel exploits. Capabilities are dropped.
  - Only /home is hidden. The rest of the system (/etc, /mnt, /media, /nix, ...) is
    visible READ-ONLY, so world-readable files there can still be read.
  - The network is NOT isolated unless you pass --offline: the game can reach the
    internet, your LAN and services listening on localhost.
  - The whole environment is forwarded, including any secrets in it (tokens, API
    keys). Use --clean-env to forward only an allow-list.
  - X11 has no client isolation: an X11 game can read other X11 windows' input.
    Prefer Wayland. PulseAudio/PipeWire access also allows recording the microphone
    (--no-audio). Input devices expose all keyboard/mouse events (--no-input).
  - D-Bus is blocked, so desktop notifications, portals and screensaver inhibition
    from the game will not work (--allow-dbus restores them, and the escape risk).
  - /tmp and /run are private and nearly empty; setuid wrappers (sudo) are useless.

  Steam
  - Achievements, stats and cloud saves go through the Steam client (local IPC via
    ~/.steam, /dev/shm and the client's loopback ports), not the game's own
    internet access. A bare network namespace hides the host loopback and breaks
    them (SteamAPI_Init fails), which is why --offline forwards loopback ports.
  - With --offline, a host service that starts listening after the game has
    started becomes reachable within about a second (pasta rescans ports).
  - The PID namespace is shared with the host (see --unshare-pid), so the game can
    list your processes and read the command line/environment of same-user ones.
  - Steam's own container layer (pressure-vessel) runs nested inside this sandbox
    and may misbehave; use --verbose to see the exact command when debugging.
  - For Proton launches (Steam sets STEAM_COMPAT_*) only the game's install dir,
    Proton prefix, shader cache, workshop content, Proton/runtime dirs (read-write,
    pressure-vessel needs it) and a read-only slice of the Steam dir (client
    libraries, overlay, runtime) are mounted. Other games' prefixes and Steam's login/config files stay hidden, and
    games in any library work. Native Linux games get no STEAM_COMPAT_* variables, so
    they get the whole Steam dir read-write and need --mount-dir for a game in
    another library. If a Proton game fails to start, retry with --steam-full.
  - Steam's LD_LIBRARY_PATH/LD_PRELOAD are hidden from bwrap itself and only set
    inside the sandbox, so Steam's runtime libraries cannot break the host tools.
  - Paths from LD_PRELOAD, LD_LIBRARY_PATH and PATH that live under $HOME (Steam
    runtime, overlay) are bound read-only automatically.
  - With --offline the abstract X11 socket is unreachable; X/Xwayland still work
    via /tmp/.X11-unix. An X server that only listens abstractly will not.

  Tips
  - Use --dry-run to inspect exactly what will be mounted and unshared, and --log
    FILE as a Steam launch option to see why a game failed (Steam hides stderr).
  - License: GPL-3.0-only (derived in part from killfrenzy96/steam-linux-sandbox).
  - Options can be written '--opt VALUE' or '--opt=VALUE'; the first argument that
    is not an option (or everything after --) starts the command.
  - '~', relative and absolute paths are accepted. Bound paths keep the same
    location inside the sandbox unless you give SRC:DST; keep that default for
    Steam dirs, since symlinks under ~/.steam point at absolute paths.
EOF
}

die() {
  echo "$prog: $*" >&2
  exit 2
}

HOME=${HOME:?HOME is not set}
home=${HOME%/}
rt=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}

# Mount tables are entries "DST<TAB>MODE<TAB>SRC<TAB>CREATE" (MODE = rw|ro).
mounts=()
unmounts=()
unset_env=()
keep_env=()
extra_devs=()
private_home=''
offline=0 allow_dbus=0 audio=1 gpu=1 input=1 unshare_pid=0 clean_env=0
default_dirs=1 dry_run=0 verbose=0 steam_full=0 log_file=''
steam_symlinks=()

# Always created on the host if missing (Steam would recreate them anyway).
DEFAULT_RW_CREATE=(
  .steam
  .local/share/Steam
)
# Mounted only if they already exist on the host.
DEFAULT_RW_EXISTING=(
  # Native game saves/config
  .config/unity3d
  .config/godot
  .local/share/godot
  ".local/share/Paradox Interactive"
  .local/share/Terraria
  .config/StardewValley
  ".local/share/Larian Studios"
  .local/share/feral-interactive
  .local/share/aspyr-media
  # Shader caches
  .cache/mesa_shader_cache
  .cache/mesa_shader_cache_db
  .cache/radv_builtin_shaders
  .cache/nvidia
  .cache/dxvk
  .nv
)
DEFAULT_RO_EXISTING=(
  .config/MangoHud
)

abspath() {
  local p=$1
  # shellcheck disable=SC2088 # literal tilde match is intended
  case $p in
    '~') p=$home ;;
    '~/'*) p=$home/${p#'~/'} ;;
    /*) ;;
    *) p=$home/$p ;;
  esac
  while [[ $p == */ && $p != / ]]; do p=${p%/}; done
  printf '%s' "$p"
}

add_mount() { # MODE SPEC CREATE
  local mode=$1 spec=$2 create=$3 src dst
  [[ -n $spec ]] || die "empty path given to mount option"
  if [[ $spec == *:* ]]; then
    src=${spec%%:*}
    dst=${spec#*:}
  else
    src=$spec dst=$spec
  fi
  add_mount_raw "$mode" "$(abspath "$src")" "$(abspath "$dst")" "$create"
}

add_mount_raw() { # MODE SRC DST CREATE (paths already absolute, no ':' parsing)
  mounts+=("$3"$'\t'"$1"$'\t'"$2"$'\t'"$4")
}

# True if $1 is, or is inside, a path that is already in the mount list.
covered() {
  local entry d
  for entry in "${mounts[@]}"; do
    d=${entry%%$'\t'*}
    [[ $1 == "$d" || $1 == "$d"/* ]] && return 0
  done
  return 1
}

# Proton launches: mount just what this game needs instead of the whole Steam dir.
add_steam_narrow() {
  local steam_root=${STEAM_COMPAT_CLIENT_INSTALL_PATH:-$home/.local/share/Steam}
  local p l
  local -a tool_paths
  add_mount_raw rw "$STEAM_COMPAT_INSTALL_PATH" "$STEAM_COMPAT_INSTALL_PATH" 0
  for p in "${STEAM_COMPAT_DATA_PATH:-}" "${STEAM_COMPAT_SHADER_PATH:-}"; do
    [[ -z $p ]] || add_mount_raw rw "$p" "$p" 0
  done
  if [[ -n ${SteamAppId:-} && $STEAM_COMPAT_INSTALL_PATH == */common/* ]]; then
    p=${STEAM_COMPAT_INSTALL_PATH%%/common/*}/workshop/content/$SteamAppId
    add_mount_raw ro "$p" "$p" 0
  fi
  IFS=: read -r -a tool_paths <<<"${STEAM_COMPAT_TOOL_PATHS:-}"
  # Read-write on purpose: pressure-vessel creates lock files (e.g. files/.ref)
  # inside the Steam Linux Runtime dir and fails with EROFS otherwise. The cost is
  # that the game can modify Proton/runtime installs shared with other games.
  for p in "${tool_paths[@]}"; do
    [[ -z $p ]] || add_mount_raw rw "$p" "$p" 0
  done
  # Client libraries, overlay and Steam Linux Runtime; never config/login files.
  for p in "$steam_root"/ubuntu12_32 "$steam_root"/ubuntu12_64 \
    "$steam_root"/linux32 "$steam_root"/linux64 "$steam_root"/steamrt*; do
    add_mount_raw ro "$p" "$p" 0
  done
  # Binding a ~/.steam symlink would bind its target (the whole Steam dir), so
  # recreate the links instead; their targets are the dirs bound above.
  for l in steam.pid steam.pipe; do
    add_mount_raw ro "$home/.steam/$l" "$home/.steam/$l" 0
  done
  for l in bin bin32 bin64 root sdk32 sdk64 steam; do
    if [[ -L $home/.steam/$l ]]; then
      steam_symlinks+=("$(readlink "$home/.steam/$l")"$'\t'"$home/.steam/$l")
    fi
  done
}

# Steam runtime/overlay paths under $HOME that the blanked home would hide.
add_env_path_mounts() {
  local var p sep
  local -a parts
  for var in LD_PRELOAD LD_LIBRARY_PATH PATH; do
    # LD_PRELOAD may be space-separated; the others only use ':' (and may contain spaces).
    if [[ $var == LD_PRELOAD ]]; then sep=': '; else sep=':'; fi
    IFS=$sep read -r -a parts <<<"${!var:-}"
    for p in "${parts[@]}"; do
      [[ $p == "$home"/* ]] || continue
      p=$(abspath "$p")
      covered "$p" || add_mount_raw ro "$p" "$p" 0
    done
  done
}

# ---- argument parsing -------------------------------------------------------
user_mounts=()
while (($#)); do
  arg=$1
  shift
  val='' inline=0
  if [[ $arg == --*=* ]]; then
    val=${arg#*=}
    arg=${arg%%=*}
    inline=1
  fi
  case $arg in
    --mount-dir | --mount-ro-dir | --unmount-dir | --home | --unset-env | --keep-env | --mount-dev | --log)
      if ((!inline)); then
        (($#)) || die "$arg requires a value"
        val=$1
        shift
      fi
      ;;
  esac
  case $arg in
    --mount-dir) user_mounts+=("rw"$'\t'"$val") ;;
    --mount-ro-dir) user_mounts+=("ro"$'\t'"$val") ;;
    --unmount-dir) unmounts+=("$(abspath "$val")") ;;
    --no-default-dirs) default_dirs=0 ;;
    --home) private_home=$(abspath "$val") ;;
    --offline) offline=1 ;;
    --allow-dbus) allow_dbus=1 ;;
    --no-audio) audio=0 ;;
    --no-gpu) gpu=0 ;;
    --no-input) input=0 ;;
    --steam-full) steam_full=1 ;;
    --log) log_file=$(abspath "$val") ;;
    --mount-dev) extra_devs+=("$val") ;;
    --share-pid) ;; # deprecated: sharing is the default now
    --unshare-pid) unshare_pid=1 ;;
    --clean-env) clean_env=1 ;;
    --keep-env) keep_env+=("$val") ;;
    --unset-env) unset_env+=("$val") ;;
    -n | --dry-run) dry_run=1 ;;
    -v | --verbose) verbose=1 ;;
    -h | --help)
      usage
      exit 0
      ;;
    --) break ;;
    -*) die "unknown option: $arg (see --help)" ;;
    *)
      set -- "$arg" "$@"
      break
      ;;
  esac
done
(($#)) || {
  usage >&2
  exit 2
}

# ---- mount list -------------------------------------------------------------
narrow_steam=0
if ((default_dirs && !steam_full)) && [[ -n ${STEAM_COMPAT_INSTALL_PATH:-} ]]; then
  narrow_steam=1
fi
if ((default_dirs)); then
  if ((narrow_steam)); then
    add_steam_narrow
  else
    for d in "${DEFAULT_RW_CREATE[@]}"; do add_mount rw "$d" 1; done
  fi
  for d in "${DEFAULT_RW_EXISTING[@]}"; do add_mount rw "$d" 0; done
  for d in "${DEFAULT_RO_EXISTING[@]}"; do add_mount ro "$d" 0; done
fi
for entry in "${user_mounts[@]}"; do
  add_mount "${entry%%$'\t'*}" "${entry#*$'\t'}" 1
done
((default_dirs)) && add_env_path_mounts

# Apply --unmount-dir; anything unmatched outside $HOME becomes a tmpfs "hide".
kept=()
hide=()
for u in "${unmounts[@]}"; do
  matched=0
  for entry in "${mounts[@]}"; do
    [[ ${entry%%$'\t'*} == "$u" ]] && matched=1
  done
  if ((!matched)) && [[ $u != "$home" && $u != "$home"/* ]]; then hide+=("$u"); fi
done
for entry in "${mounts[@]}"; do
  skip=0
  for u in "${unmounts[@]}"; do
    [[ ${entry%%$'\t'*} == "$u" ]] && skip=1
  done
  ((skip)) || kept+=("$entry")
done
# Parents before children so a nested mount is never shadowed.
if ((${#kept[@]})); then
  mapfile -d '' -t kept < <(printf '%s\0' "${kept[@]}" | sort -z)
fi

# ---- bwrap command ----------------------------------------------------------
bw=(
  bwrap
  --die-with-parent --new-session
  --unshare-ipc --unshare-uts --unshare-cgroup-try
  --cap-drop ALL
  --ro-bind / /
)
((unshare_pid)) && bw+=(--unshare-pid)

# /dev: a minimal devtmpfs (null, zero, urandom, tty, pts, ...) plus an explicit
# allow-list. Binding all of /dev would expose block devices, /dev/kmsg, /dev/fuse,
# /dev/tpm*, /dev/kvm, webcams, ... The host /dev/shm is kept: the Steamworks
# API/overlay talk to the Steam client through it.
bw+=(--dev /dev --bind-try /dev/shm /dev/shm)
shopt -s nullglob
devs=(/dev/ntsync) # Proton's NT sync primitives
((gpu)) && devs+=(/dev/dri /dev/nvidia*)
((input)) && devs+=(/dev/input /dev/hidraw*)
devs+=("${extra_devs[@]}")
for dev in "${devs[@]}"; do bw+=(--dev-bind-try "$dev" "$dev"); done
shopt -u nullglob
bw+=(--proc /proc --tmpfs /tmp --bind-try /tmp/.X11-unix /tmp/.X11-unix)

# /run holds sockets that would let the game talk to system daemons (docker,
# D-Bus, ...). Start empty and re-add only what NixOS userspace needs.
bw+=(--tmpfs /run)
run_paths=(opengl-driver opengl-driver-32 current-system booted-system wrappers udev)
# nscd and systemd-resolved answer DNS queries over unix sockets, which would let
# an --offline game resolve (and so leak data through) names.
((offline)) || run_paths+=(systemd/resolve nscd)
for p in "${run_paths[@]}"; do
  bw+=(--ro-bind-try "/run/$p" "/run/$p")
done
((allow_dbus)) && bw+=(--ro-bind-try /run/dbus /run/dbus)

# $HOME: hide every other user's home, then either a private dir or an empty tmpfs.
[[ $home == /home/* ]] && bw+=(--tmpfs /home)
if [[ -n $private_home ]]; then
  ((dry_run)) || mkdir -p -- "$private_home"
  bw+=(--bind "$private_home" "$home")
else
  bw+=(--tmpfs "$home")
fi
for entry in "${steam_symlinks[@]}"; do
  bw+=(--symlink "${entry%%$'\t'*}" "${entry#*$'\t'}")
done

# Runtime dir: only display/audio sockets (and the session bus if asked).
bw+=(--perms 0700 --tmpfs "$rt")
shopt -s nullglob
sockets=("$rt"/wayland-* "$rt"/xauth_*)
((audio)) && sockets+=("$rt"/pulse "$rt"/pipewire-*)
((allow_dbus)) && sockets+=("$rt"/bus)
for s in "${sockets[@]}"; do bw+=(--bind "$s" "$s"); done
shopt -u nullglob
if [[ -n ${XAUTHORITY:-} && $XAUTHORITY != "$rt"/* ]]; then
  bw+=(--ro-bind-try "$XAUTHORITY" "$XAUTHORITY")
fi

for h in "${hide[@]}"; do bw+=(--tmpfs "$h"); done

for entry in "${kept[@]}"; do
  IFS=$'\t' read -r dst mode src create <<<"$entry"
  if [[ $create == 1 ]]; then
    [[ -e $src ]] || ((dry_run)) || mkdir -p -- "$src"
    flag=--bind
  else
    flag=--bind-try
  fi
  [[ $mode == ro ]] && flag=${flag/--bind/--ro-bind}
  bw+=("$flag" "$src" "$dst")
done

# Environment (bwrap inherits ours; this only trims).
if ((clean_env)); then
  bw+=(--clearenv)
  allow=(
    PATH HOME USER LOGNAME SHELL TERM TZ LANG LANGUAGE 'LC_*' LOCALE_ARCHIVE
    DISPLAY 'WAYLAND_*' XAUTHORITY 'XDG_*' 'SDL_*' 'QT_*' 'GDK_*'
    'STEAM*' 'Steam*' GAMEID 'PROTON_*' 'DXVK_*' 'VKD3D_*' 'WINE*' 'ENABLE_*'
    'MANGOHUD*' 'GAMEMODE*' 'PRESSURE_VESSEL_*' 'LD_*'
    'MESA_*' 'RADV_*' 'AMD_*' 'LIBGL_*' '__GL_*' '__NV_*' '__VK_*' 'VK_*'
    'PULSE_*' 'PIPEWIRE_*' 'FONTCONFIG_*' 'NIX_*' 'NIXOS_*'
    "${keep_env[@]}"
  )
  while IFS= read -r -d '' kv; do
    name=${kv%%=*}
    for pat in "${allow[@]}"; do
      # shellcheck disable=SC2254 # glob patterns are intended
      case $name in
        $pat)
          bw+=(--setenv "$name" "${kv#*=}")
          break
          ;;
      esac
    done
  done < <(env -0)
fi
# The host tools run without Steam's LD_* (see launch below); restore for the game.
[[ -z ${LD_LIBRARY_PATH+x} ]] || bw+=(--setenv LD_LIBRARY_PATH "$LD_LIBRARY_PATH")
[[ -z ${LD_PRELOAD+x} ]] || bw+=(--setenv LD_PRELOAD "$LD_PRELOAD")
((allow_dbus)) || bw+=(--unsetenv DBUS_SESSION_BUS_ADDRESS)
for v in "${unset_env[@]}"; do bw+=(--unsetenv "$v"); done

launch=(env -u LD_LIBRARY_PATH -u LD_PRELOAD "${bw[@]}" -- "$@")
# --offline: the game runs inside a network namespace that has no address or route
# (no --config-net), so nothing is reachable except the host loopback ports that
# pasta forwards into it. Inbound forwarding is disabled, and port 53 is skipped.
pasta_args=(
  --quiet --no-map-gw --no-dhcp --no-dhcpv6 --no-ndp --no-ra
  -t none -u none
  -T '1-65535,~53,auto' -U '1-65535,~53,auto'
)
offline_prefix=(nsenter --user --net --preserve-credentials)
if ((dry_run)); then
  if ((offline)); then
    echo '# 1. holder: unshare --user --map-current-user --net -- setpriv --pdeathsig KILL sleep infinity'
    printf '# 2. pasta '
    printf '%q ' "${pasta_args[@]}"
    echo '<holder-pid>'
    printf '# 3. '
    printf '%q ' env -u LD_LIBRARY_PATH -u LD_PRELOAD "${offline_prefix[@]}" --target '<holder-pid>' --
    echo "(bwrap command below)"
  fi
  printf '%q ' "${launch[@]}"
  echo
  exit 0
fi
if [[ -n $log_file ]]; then
  (umask 077 && : >>"$log_file") || die "cannot write to $log_file"
  # Timestamp every line (to the second) so slow phases can be located.
  exec > >(
    while IFS= read -r line; do
      printf '%(%H:%M:%S)T %s\n' -1 "$line"
    done >>"$log_file"
  ) 2>&1
  verbose=1
fi

# Create the user+network namespaces first, attach pasta to them, and only then
# start bwrap inside them. pasta must NOT be attached to the sandbox itself: the
# sandbox drops its privileges within milliseconds, after which joining its
# namespaces fails with EPERM. The holder is a plain sleeping process, so pasta can
# attach at leisure. It dies with this process (pdeathsig; we exec into the game
# below, so the pid stays the same), and pasta exits when the holder's netns goes.
# Fails closed: if anything goes wrong the game is never started.
setup_offline() {
  local mine holder i
  mine=$(readlink /proc/self/ns/net)
  (
    unset LD_LIBRARY_PATH LD_PRELOAD
    exec unshare --user --map-current-user --net -- setpriv --pdeathsig KILL sleep infinity
  ) &
  holder=$!
  for ((i = 0; i < 100; i++)); do
    # The final exec (sleep) has happened once comm says so; the netns is then final.
    if [[ $(cat "/proc/$holder/comm" 2>/dev/null || true) == sleep &&
      $(readlink "/proc/$holder/ns/net" 2>/dev/null || true) != "$mine" ]]; then
      break
    fi
    sleep 0.05
  done
  if ((i == 100)) ||
    ! (unset LD_LIBRARY_PATH LD_PRELOAD; exec pasta "${pasta_args[@]}" "$holder"); then
    kill -KILL "$holder" 2>/dev/null || true
    die "could not set up the offline network; the game was not started"
  fi
  launch=(env -u LD_LIBRARY_PATH -u LD_PRELOAD "${offline_prefix[@]}" --target "$holder" -- "${bw[@]}" -- "$@")
}

if ((offline)); then
  SECONDS=0
  setup_offline "$@"
  ((verbose)) && echo "$prog: offline network ready after ${SECONDS}s" >&2
fi
if ((verbose)); then
  printf '%s: %s: ' "$prog" "$(date -Is)" >&2
  printf '%q ' "${launch[@]}" >&2
  echo >&2
fi
exec "${launch[@]}"
