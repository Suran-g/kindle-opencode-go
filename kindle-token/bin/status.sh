#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"
. "$BASE/bin/pidutil.sh"
[ -f "$BASE/etc/secrets.env" ] && . "$BASE/etc/secrets.env"

OUT="/mnt/us/documents/kindle-token-status.txt"
PIDFILE="$BASE/var/dashboard.pid"

{
    echo "time: $(date)"
    echo "pidfile: $PIDFILE"
    if [ -f "$PIDFILE" ]; then
        PID=$(cat "$PIDFILE" 2>/dev/null || echo 0)
        echo "pid: $PID"
        if is_dashboard_pid "$PID"; then
            echo "running: yes"
        else
            echo "running: no"
        fi
    else
        echo "running: no"
    fi
    echo "mode: local"
    echo "style: ${LOCAL_STYLE:-normal} / bar ${BAR_STYLE:-cli}"
    echo "refresh: every ${REFRESH_INTERVAL:-60}s; full every ${FULL_REFRESH_EVERY:-30}"
    echo "api key: $([ -n "${OPENCODE_GO_API_KEY:-}" ] && echo set || echo missing)"
    echo "image: /tmp/kindle-token-dash.png"
    if [ -f /tmp/kindle-token-dash.png ]; then
        ls -l /tmp/kindle-token-dash.png
    else
        echo "no image"
    fi
    TOUCHPID=$(cat /tmp/kindle-token-touchd.pid 2>/dev/null || echo 0)
    echo "touchd: $TOUCHPID"
    if is_touchd_pid "$TOUCHPID"; then
        echo "touchd running: yes"
    else
        echo "touchd running: no"
    fi
    echo "--- log tail ---"
    tail -n 30 "$BASE/var/dashboard.log" 2>/dev/null
} >"$OUT"

exit 0
