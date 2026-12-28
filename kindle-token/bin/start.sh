#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"
. "$BASE/bin/pidutil.sh"

PIDFILE="$BASE/var/dashboard.pid"
LOG="$BASE/var/dashboard.log"
mkdir -p "$BASE/var"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

if [ -f "$PIDFILE" ]; then
    PID=$(cat "$PIDFILE" 2>/dev/null || echo 0)
    if is_dashboard_pid "$PID"; then
        log "already running pid=$PID"
        exit 0
    fi
    log "ignoring stale pidfile pid=${PID:-0}"
    rm -f "$PIDFILE"
fi

rm -f "$BASE/STOP"

# Keep the e-ink panel awake while the dashboard is running.
lipc-set-prop com.lab126.powerd preventScreenSaver 1 >/dev/null 2>&1 \
    || log "preventScreenSaver failed"

nohup /bin/sh "$BASE/bin/loop.sh" >>"$LOG" 2>&1 &
echo $! >"$PIDFILE"
sleep 1

PID=$(cat "$PIDFILE" 2>/dev/null || echo 0)
if ! is_dashboard_pid "$PID"; then
    log "loop failed to start pid=${PID:-0}"
    rm -f "$PIDFILE"
    exit 1
fi

log "started pid=$PID run_minutes=${RUN_MINUTES:-0}"

# Touch listener for the hidden top-right settings page.
echo dash > /tmp/kindle-token-ui.mode
if [ -x /usr/bin/evtest ] && [ -x /usr/bin/script ]; then
    rm -f /tmp/kindle-token-touchd.pid
    nohup setsid /bin/sh "$BASE/bin/touchd.sh" >>"$LOG" 2>&1 &
    sleep 1
    TPID=$(cat /tmp/kindle-token-touchd.pid 2>/dev/null || echo 0)
    if is_touchd_pid "$TPID"; then
        log "touchd started pid=$TPID"
    else
        log "touchd failed to start"
    fi
else
    log "evtest/script missing; settings hotspot disabled"
fi

start_kiosk_ssh() {
    [ -x "${DROPBEAR_BIN:-}" ] || { log "kiosk dropbear missing"; return 1; }
    [ -s /mnt/us/koreader/settings/SSH/authorized_keys ] \
        || { log "kiosk authorized_keys missing"; return 1; }
    if [ -f /tmp/dropbear_kiosk.pid ]; then
        DPID=$(cat /tmp/dropbear_kiosk.pid 2>/dev/null || echo 0)
        if [ "${DPID:-0}" -gt 0 ] && kill -0 "$DPID" 2>/dev/null; then
            log "kiosk ssh already running pid=$DPID"
            return 0
        fi
    fi
    (cd /mnt/us/koreader && nohup ./dropbear -E -R \
        -p "${KIOSK_SSH_PORT:-2223}" -P /tmp/dropbear_kiosk.pid -s \
        >>"$LOG" 2>&1 &)
    sleep 1
    DPID=$(cat /tmp/dropbear_kiosk.pid 2>/dev/null || echo 0)
    if [ "${DPID:-0}" -gt 0 ] && kill -0 "$DPID" 2>/dev/null; then
        log "kiosk ssh started pid=$DPID port=${KIOSK_SSH_PORT:-2223}"
        return 0
    fi
    log "kiosk ssh failed to start"
    return 1
}

# Optional kiosk mode. KUAL itself is a framework app, so it exits too.
# Start an independent dropbear first, otherwise stopping lab126_gui would
# also take down KOReader's SSH server.
if [ "${STOP_FRAMEWORK:-0}" = "1" ]; then
    if start_kiosk_ssh; then
        sleep 1
        if stop lab126_gui >/dev/null 2>&1; then
            log "framework stopped"
        else
            log "framework stop failed"
        fi
    else
        log "kiosk SSH unavailable; leaving framework running"
    fi
fi

exit 0
