#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"

LOG="$BASE/var/dashboard.log"
MODE_FILE=/tmp/kindle-token-ui.mode

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

clean_refresh() {
    n=0
    while [ "$n" -lt 3 ]; do
        "$EIPS_BIN" -g /tmp/kindle-token-dash.png -w gc16 -f >/dev/null 2>&1 || true
        sleep 1
        n=$((n + 1))
    done
    log "settings clean refresh x3"
}

case "${1:-}" in
    exit)
        log "settings exit requested"
        # Detach: stop.sh kills the whole touchd process group, which includes
        # this action's parent awk; a detached stop.sh must survive.
        setsid /bin/sh "$BASE/bin/stop.sh" </dev/null >/dev/null 2>&1 &
        exit 0
        ;;
    normal|invert)
        sed -i "s/^LOCAL_STYLE=.*/LOCAL_STYLE=\"$1\"/" "$BASE/etc/config.env"
        echo dash >"$MODE_FILE"
        log "settings style=$1"
        /bin/sh "$BASE/bin/local_render.sh"
        clean_refresh
        ;;
    bar_cli|bar_solid)
        style=${1#bar_}
        sed -i "s/^BAR_STYLE=.*/BAR_STYLE=\"$style\"/" "$BASE/etc/config.env"
        echo dash >"$MODE_FILE"
        log "settings bar=$style"
        /bin/sh "$BASE/bin/local_render.sh"
        clean_refresh
        ;;
    close)
        echo dash >"$MODE_FILE"
        log "settings close"
        if [ -s /tmp/kindle-token-dash.png ]; then
            "$EIPS_BIN" -g /tmp/kindle-token-dash.png -f >/dev/null 2>&1 || true
        else
            /bin/sh "$BASE/bin/local_render.sh"
        fi
        ;;
esac
exit 0
