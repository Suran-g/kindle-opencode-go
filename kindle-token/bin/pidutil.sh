#!/bin/sh
# Shared PID-file helpers. A PID is only trusted if /proc/<pid>/cmdline
# matches the expected script; PIDs can be reused after a reboot.

pid_matches_script() {
    pid=${1:-0}
    script=${2:-}
    case "$pid" in
        ''|*[!0-9]*) return 1 ;;
    esac
    [ "$pid" -gt 0 ] || return 1
    [ -n "$script" ] || return 1
    kill -0 "$pid" 2>/dev/null || return 1
    [ -r "/proc/$pid/cmdline" ] || return 1
    cmdline=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null) || return 1
    case "$cmdline" in
        *"$script"*) return 0 ;;
    esac
    return 1
}

is_dashboard_pid() {
    pid_matches_script "${1:-0}" "$BASE/bin/loop.sh"
}

is_touchd_pid() {
    pid_matches_script "${1:-0}" "$BASE/bin/touchd.sh"
}
