#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"

PIDFILE="$BASE/var/dashboard.pid"
LOG="$BASE/var/dashboard.log"
echo $$ >"$PIDFILE"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

cleanup() {
    CURRENT=$(cat "$PIDFILE" 2>/dev/null || echo 0)
    if [ "${CURRENT:-0}" = "$$" ]; then
        rm -f "$PIDFILE"
    fi
    lipc-set-prop com.lab126.powerd preventScreenSaver 0 >/dev/null 2>&1 || true
    if [ "${STOP_FRAMEWORK:-0}" = "1" ]; then
        start lab126_gui >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT
trap 'exit 0' INT
trap '' TERM

START=$(date +%s)
LAST_FETCH=0
TICK=0

log "loop start pid=$$"

while :; do
    [ -f "$BASE/STOP" ] && { log "STOP file"; break; }

    NOW=$(date +%s)
    if [ "${RUN_MINUTES:-0}" -gt 0 ] && [ $((NOW - START)) -ge $((RUN_MINUTES * 60)) ]; then
        log "RUN_MINUTES reached"
        break
    fi

    TICK=$((TICK + 1))
    if [ $((TICK % 30)) -eq 1 ]; then
        lipc-set-prop com.lab126.powerd preventScreenSaver 1 >/dev/null 2>&1 || true
    fi

    # Normal cadence: redraw the image with a partial e-ink update.
    if [ "$LAST_FETCH" -eq 0 ] || [ $((NOW - LAST_FETCH)) -ge "${REFRESH_INTERVAL:-60}" ]; then
        if /bin/sh "$BASE/bin/local_render.sh" >>"$LOG" 2>&1; then
            log "local render ok"
        else
            log "local render failed; keeping last image"
        fi
        LAST_FETCH=$NOW
    fi

    sleep 5
done

log "loop exit"
exit 0
