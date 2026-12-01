#!/bin/sh

export MOZ_ENABLE_WAYLAND=1
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP="XFCE"
export GDK_SCALE=2
export XWAYLAND_FORCE_SCALE=2

# Session bus at a fixed path, so shells that outlive this session (zellij)
# reach whichever river session is current. No guid= in the address on
# purpose: a stale guid makes clients refuse the next session's bus.
: "${XDG_RUNTIME_DIR:?}"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
dbus_pid=$(dbus-daemon --session --address="$DBUS_SESSION_BUS_ADDRESS" --fork --print-pid) || exit 1
trap 'kill "$dbus_pid" 2>/dev/null' EXIT
trap 'exit 1' HUP INT TERM

logdir="${XDG_STATE_HOME:-$HOME/.local/state}/river"
mkdir -p "$logdir"
ls -t "$logdir"/river-*.log 2>/dev/null | tail -n +10 | xargs -r rm --   # keep the 10 newest
river -log-level info > "$logdir/river-$(date +%F-%H%M%S).log" 2>&1
