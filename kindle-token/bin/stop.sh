#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"
. "$BASE/bin/pidutil.sh"

PIDFILE="$BASE/var/dashboard.pid"
LOG="$BASE/var/dashboard.log"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

# Prevent two stop.sh instances from racing (e.g. a duplicated touch event).
STOP_LOCK=/tmp/kindle-token-stop.lock
if [ -d "$STOP_LOCK" ]; then
    SPID=$(cat "$STOP_LOCK/pid" 2>/dev/null || echo 0)
    if [ "${SPID:-0}" -gt 0 ] && kill -0 "$SPID" 2>/dev/null; then
        log "stop already running pid=$SPID"
        exit 0
    fi
    rm -rf "$STOP_LOCK"
fi
mkdir "$STOP_LOCK" 2>/dev/null || { log "stop lock busy"; exit 0; }
echo $$ >"$STOP_LOCK/pid"
trap 'rm -rf "$STOP_LOCK"' EXIT

# Stop the touch listener's whole process group. touchd.sh is started with
# setsid, so its evtest/script/awk children are in the same group.
if [ -f /tmp/kindle-token-touchd.pid ]; then
    TPID=$(cat /tmp/kindle-token-touchd.pid 2>/dev/null || echo 0)
    if is_touchd_pid "$TPID"; then
        kill -TERM -"$TPID" 2>/dev/null || kill -TERM "$TPID" 2>/dev/null || true
        sleep 1
        kill -KILL -"$TPID" 2>/dev/null || kill -KILL "$TPID" 2>/dev/null || true
    elif [ "${TPID:-0}" -gt 0 ]; then
        log "ignoring stale touchd pid=$TPID"
    fi
fi
rm -f /tmp/kindle-token-touchd.pid /tmp/kindle-token-ui.mode

if [ -f "$PIDFILE" ]; then
    PID=$(cat "$PIDFILE" 2>/dev/null || echo 0)
    if is_dashboard_pid "$PID"; then
        kill -INT "$PID" 2>/dev/null || true
        i=0
        while [ "$i" -lt 8 ] && is_dashboard_pid "$PID"; do
            sleep 1
            i=$((i + 1))
        done
        # Re-check identity before escalating: the PID may have exited and
        # been reused during the wait.
        if is_dashboard_pid "$PID"; then
            kill -9 "$PID" 2>/dev/null || true
        fi
        log "killed pid=$PID"
    elif [ "${PID:-0}" -gt 0 ] && kill -0 "$PID" 2>/dev/null; then
        log "ignoring stale pidfile pid=$PID"
    fi
fi

rm -f "$PIDFILE" "$BASE/STOP"

# Clean the panel so a stale dashboard does not stay on screen.
if [ -x "$EIPS_BIN" ]; then
    "$EIPS_BIN" -c >/dev/null 2>&1 || true
fi

lipc-set-prop com.lab126.powerd preventScreenSaver 0 >/dev/null 2>&1 || true

if [ "${STOP_FRAMEWORK:-0}" = "1" ]; then
    if ! initctl status lab126_gui 2>/dev/null | grep -q 'start/running'; then
        # Never auto-reboot on a failed GUI start: that turns a UI failure into
        # a device reboot. Leave the panel cleared and log it for manual recovery.
        start lab126_gui >/dev/null 2>&1 \
            || initctl start lab126_gui >/dev/null 2>&1 \
            || true
        sleep 1
        if ! initctl status lab126_gui 2>/dev/null | grep -q 'start/running'; then
            log "framework start failed; not rebooting"
            log "lab126_gui is not running after stop.sh"
        fi
    fi
fi

exit 0
