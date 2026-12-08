#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"

LOG="$BASE/var/dashboard.log"
MODE_FILE=/tmp/kindle-token-ui.mode
PBM=/tmp/kindle-token-settings.pbm
PNG=/tmp/kindle-token-settings.png

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

echo settings >"$MODE_FILE"

NORMAL=1
[ "${LOCAL_STYLE:-normal}" = "invert" ] && NORMAL=0
BAR_CLI=1
[ "${BAR_STYLE:-cli}" = "solid" ] && BAR_CLI=0

"$AWK_BIN" -v fontfile="$FONT8X8" -v normal_selected="$NORMAL" \
    -v bar_cli_selected="$BAR_CLI" \
    -f "$BASE/bin/settings.awk" >"$PBM" || { log "settings awk failed"; exit 1; }

"$CONVERT_BIN" "$PBM" -rotate 90 -fill "gray50" -draw "point 0,0" \
    -type Grayscale -depth 8 "$PNG" || { log "settings convert failed"; exit 1; }

"$EIPS_BIN" -g "$PNG" -f >/dev/null 2>&1 || { log "settings eips failed"; exit 1; }
log "settings shown normal=$NORMAL"
exit 0
