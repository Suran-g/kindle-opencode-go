#!/bin/sh
set -u

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
. "$BASE/etc/config.env"
TZ_OFFSET="${TZ_OFFSET:-UTC-8}"
[ -f "$BASE/etc/secrets.env" ] && . "$BASE/etc/secrets.env"

LOG="$BASE/var/dashboard.log"
JSON="/tmp/kindle-token-quota.json"
TMPJSON="/tmp/kindle-token-quota.tmp"
HDR="/tmp/kindle-token-headers"
PBM="/tmp/kindle-token-dash.pbm"
PNG="/tmp/kindle-token-dash.png"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOG"; }

MODE_FILE=/tmp/kindle-token-ui.mode
if [ -f "$MODE_FILE" ] && [ "$(cat "$MODE_FILE" 2>/dev/null)" = "settings" ]; then
    log "settings open; skip render"
    exit 0
fi

[ -n "${OPENCODE_GO_API_KEY:-}" ] || { log "missing OPENCODE_GO_API_KEY"; exit 1; }

FETCH_OK=1
CURL_TIME=$("$CURL_BIN" -fsS --connect-timeout 10 --max-time 30 \
    -D "$HDR" -o "$TMPJSON" -w '%{time_total}' \
    -H "Authorization: Bearer $OPENCODE_GO_API_KEY" \
    -H "User-Agent: opencode/2.4.4" \
    -H "Accept: application/json" \
    "https://opencode.ai/inference/go/v1/usage" 2>/dev/null)
if [ $? -ne 0 ] || [ ! -s "$TMPJSON" ]; then
    FETCH_OK=0
    rm -f "$TMPJSON"
    if [ -s "$JSON" ]; then
        log "quota fetch failed; using cached quota"
    else
        log "quota fetch failed; no cache"
        exit 1
    fi
else
    mv "$TMPJSON" "$JSON"

    # Use the HTTP Date header as a trusted clock source. The Kindle RTC can
    # be far off, and reset times are otherwise misleading.
    DATE_LINE=$(sed -n 's/^[Dd]ate: //p' "$HDR" | head -n 1)
    if [ -n "$DATE_LINE" ]; then
        set -- $DATE_LINE
        if [ $# -ge 5 ]; then
            case "$3" in
                Jan) MM=01;; Feb) MM=02;; Mar) MM=03;; Apr) MM=04;;
                May) MM=05;; Jun) MM=06;; Jul) MM=07;; Aug) MM=08;;
                Sep) MM=09;; Oct) MM=10;; Nov) MM=11;; Dec) MM=12;;
                *) MM="";;
            esac
            if [ -n "$MM" ]; then
                date -u -s "$4-$MM-$2 $5" >/dev/null 2>&1 \
                    || log "clock sync failed"
            fi
        fi
    fi
fi

JSON_DATA=$(cat "$JSON")

pct_of() {
    printf '%s' "$JSON_DATA" | sed -n "s/.*\"$1\":{[^}]*\"percent\":\([0-9][0-9]*\).*/\1/p"
}
status_of() {
    printf '%s' "$JSON_DATA" | sed -n "s/.*\"$1\":{[^}]*\"status\":\"\([^\"]*\)\".*/\1/p"
}
reset_of() {
    printf '%s' "$JSON_DATA" | sed -n "s/.*\"$1\":{[^}]*\"resetsAt\":\"\([^\"]*\)\".*/\1/p"
}

iso_to_epoch() {
    s=$(printf '%s' "$1" | sed 's/T/ /; s/\..*//; s/Z$//')
    [ -n "$s" ] || return 1
    TZ=UTC0 date -d "$s" +%s 2>/dev/null
}
fmt_epoch() {
    TZ="$TZ_OFFSET" date -d "@$1" '+%m-%d %H:%M' 2>/dev/null
}

NOW_EPOCH=$(date +%s)

ROLL_PCT=$(pct_of rolling); ROLL_PCT=${ROLL_PCT:-0}
WEEK_PCT=$(pct_of weekly); WEEK_PCT=${WEEK_PCT:-0}
MONTH_PCT=$(pct_of monthly); MONTH_PCT=${MONTH_PCT:-0}
ROLL_STATUS=$(status_of rolling)
WEEK_STATUS=$(status_of weekly)
MONTH_STATUS=$(status_of monthly)

ROLL_LEFT=$((100 - ROLL_PCT)); [ "$ROLL_LEFT" -lt 0 ] && ROLL_LEFT=0
WEEK_LEFT=$((100 - WEEK_PCT)); [ "$WEEK_LEFT" -lt 0 ] && WEEK_LEFT=0
MONTH_LEFT=$((100 - MONTH_PCT)); [ "$MONTH_LEFT" -lt 0 ] && MONTH_LEFT=0

ROLL_RESET=$(iso_to_epoch "$(reset_of rolling)")
if [ -n "$ROLL_RESET" ]; then
    while [ "$ROLL_RESET" -le "$NOW_EPOCH" ]; do
        ROLL_RESET=$((ROLL_RESET + 18000))
    done
    ROLL_RESET=$(fmt_epoch "$ROLL_RESET")
else
    ROLL_RESET="--"
fi
WEEK_RESET=$(iso_to_epoch "$(reset_of weekly)")
[ -n "$WEEK_RESET" ] && WEEK_RESET=$(fmt_epoch "$WEEK_RESET") || WEEK_RESET="--"
MONTH_RESET=$(iso_to_epoch "$(reset_of monthly)")
[ -n "$MONTH_RESET" ] && MONTH_RESET=$(fmt_epoch "$MONTH_RESET") || MONTH_RESET="--"

if [ "$FETCH_OK" = "0" ]; then
    STATUS="STALE"
elif [ "$ROLL_STATUS" = "rate-limited" ] || [ "$WEEK_STATUS" = "rate-limited" ] || [ "$MONTH_STATUS" = "rate-limited" ]; then
    STATUS="LIMITED"
elif [ "$ROLL_STATUS" = "ok" ] && [ "$WEEK_STATUS" = "ok" ] && [ "$MONTH_STATUS" = "ok" ]; then
    STATUS="OK"
else
    STATUS="ERR"
fi

TIME=$(TZ="$TZ_OFFSET" date '+%H:%M')
DATE=$(TZ="$TZ_OFFSET" date '+%Y-%m-%d %a' | tr '[:lower:]' '[:upper:]')

BATT=$(lipc-get-prop -i com.lab126.powerd battLevel 2>/dev/null | tr -cd '0-9')
[ -n "$BATT" ] || BATT="?"
[ "$BATT" = "?" ] || BATT="${BATT}%"

WIFI=$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null || echo "?")
case "$WIFI" in
    CONNECTED*) WIFI="OK" ;;
    *) WIFI="--" ;;
esac

LAT=$(printf '%s' "$CURL_TIME" | awk '{if ($1 == "") print "--"; else printf "%.1fs", $1}')
[ "$FETCH_OK" = "1" ] || LAT="--"

INVERT=0
[ "${LOCAL_STYLE:-normal}" = "invert" ] && INVERT=1
BAR_STYLE="${BAR_STYLE:-cli}"

"$AWK_BIN" -v fontfile="$FONT8X8" \
    -v time="$TIME" -v date="$DATE" \
    -v roll_left="$ROLL_LEFT" -v week_left="$WEEK_LEFT" -v month_left="$MONTH_LEFT" \
    -v roll_reset="$ROLL_RESET" -v week_reset="$WEEK_RESET" -v month_reset="$MONTH_RESET" \
    -v status="$STATUS" -v lat="$LAT" -v batt="$BATT" -v wifi="$WIFI" \
    -v invert="$INVERT" -v bar_style="$BAR_STYLE" \
    -f "$BASE/bin/dash.awk" >"$PBM" || { log "awk failed"; exit 1; }

"$CONVERT_BIN" "$PBM" -rotate 90 -fill "gray50" -draw "point 0,0" \
    -type Grayscale -depth 8 "$PNG" || { log "convert failed"; exit 1; }

if [ -f "$MODE_FILE" ] && [ "$(cat "$MODE_FILE" 2>/dev/null)" = "settings" ]; then
    log "settings opened during render; skip display"
    exit 0
fi

CNT=$(cat "$BASE/var/full_count" 2>/dev/null || echo 29)
CNT=$((CNT + 1))
if [ "$CNT" -ge "${FULL_REFRESH_EVERY:-6}" ]; then
    "$EIPS_BIN" -g "$PNG" -w gc16 -f >/dev/null 2>&1 || { log "eips full failed"; exit 1; }
    CNT=0
    WF="gc16/full"
else
    "$EIPS_BIN" -g "$PNG" -w gl16 >/dev/null 2>&1 || { log "eips failed"; exit 1; }
    WF="gl16/partial"
fi
echo "$CNT" >"$BASE/var/full_count"

log "local ok 5h=${ROLL_LEFT}% week=${WEEK_LEFT}% month=${MONTH_LEFT}% $WF"
exit 0
