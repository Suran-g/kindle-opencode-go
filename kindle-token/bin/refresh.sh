#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
LOG="$BASE/var/dashboard.log"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

/bin/sh "$BASE/bin/local_render.sh" >>"$LOG" 2>&1 \
    || log "refresh local render failed"

exit 0
