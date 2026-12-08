#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
LOG="$BASE/var/dashboard.log"
MODE_FILE=/tmp/kindle-token-ui.mode

echo $$ > /tmp/kindle-token-touchd.pid
echo dash >"$MODE_FILE"
echo "$(date '+%Y-%m-%d %H:%M:%S') touchd start pid=$$" >>"$LOG"

# script gives evtest a pty so its output is line-buffered through the pipe.
exec script -q -c "/usr/bin/evtest /dev/input/event0" /dev/null \
    | /usr/bin/awk -f "$BASE/bin/touch.awk" >>"$LOG" 2>&1
