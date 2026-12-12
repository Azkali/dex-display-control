#!/system/bin/sh
# XREAL One Pro on the Galaxy Z Fold8: 1080p at 120 Hz on every connect, in DeX and in mirroring.
#
# Four things stand in the way (see README):
# 1. In DeX the kernel passes only 50-60 Hz modes until Samsung's "high resolutions for external
#    desktop" switch is on (highres.dex makes that one call).
# 2. The composer picks the mode once, at connect: the glasses' preferred 90 Hz, unless
#    vendor.display.hdmi_cfg_idx holds "W:H:HZ:1". Any other shape crash-loops the composer.
# 3. SurfaceFlinger never changes an external display's mode later, so a change needs a reconnect.
# 4. Apps take their frame clock from the phone panel (60 Hz in DeX) until the glasses are made
#    SurfaceFlinger's pacesetter (SurfaceFlingerAIDL 84; 85 resets).

ID=3647004100000000                      # EDID bytes 8-15 of the XREAL One Pro
B=/data/adb/xreal-display
M=${0%/*}
CONN=/sys/class/drm/card0-DP-1
PROP=vendor.display.hdmi_cfg_idx
mkdir -p "$B"

HZ=$(cat "$B/hz" 2>/dev/null)
case "$HZ" in 60|90|120) ;; *) HZ=120 ;; esac
MODE=1920:1080:$HZ

log() { echo "$(date '+%F %T') $*" >> "$B/log"; }
connected() { [ "$(cat $CONN/status 2>/dev/null)" = connected ]; }
edid_id() { od -An -tx1 -j8 -N8 $CONN/edid 2>/dev/null | tr -d ' \n'; }
up() { read -r u _ < /proc/uptime; echo "${u%.*}"; }

# The external display's block of `dumpsys SurfaceFlinger --displays` (empty if none).
ext() {
    dumpsys SurfaceFlinger --displays 2>/dev/null | awk '
        /^Display /{ if (e) exit; b = ""; e = 0 }
        { b = b $0 "\n" }
        /connectionType=External/{ e = 1 }
        END{ if (e) printf "%s", b }'
}
sf_id() { ext | sed -n '1s/^Display //p'; }
# "W:H:HZ" of the active mode, and of every offered mode.
active() { ext | sed -n 's/.*activeMode={[^}]*resolution=\([0-9]*\)x\([0-9]*\), vsyncRate=\([0-9]*\)\..*/\1:\2:\3/p' | head -n 1; }
offered() { ext | sed -n 's/^ *{id=[0-9]*, hwcId=[0-9]*, resolution=\([0-9]*\)x\([0-9]*\), vsyncRate=\([0-9]*\)\..*/\1:\2:\3/p'; }
offers() { offered | grep -qx "$MODE"; }
dex() { dumpsys display 2>/dev/null | grep -F "uniqueId \"local:$(sf_id)\"" | grep -q FLAG_EXTERNAL_DEX_HOSTING; }
wait_sf() { i=0; until [ -n "$(sf_id)" ] || [ "$i" -ge 15 ]; do sleep 2; i=$((i + 1)); done; [ -n "$(sf_id)" ]; }

# Samsung's switch that lifts DeX's 60 Hz filter. Not remembered across a framework restart.
highres() {
    cp -f "$M/highres.dex" /data/local/tmp/.xreal-highres.dex && chmod 644 /data/local/tmp/.xreal-highres.dex
    # Through init's mount namespace: module scripts start in one without the ART libraries.
    r=$(nsenter -t 1 -m -- su 2000 -c "CLASSPATH=/data/local/tmp/.xreal-highres.dex app_process / DexHighRes on" </dev/null 2>&1 | tail -n 1)
    rm -f /data/local/tmp/.xreal-highres.dex
    log "high-resolution switch: $r"
}

reconnect() {
    touch "$B/busy"
    echo off > $CONN/status; sleep 2
    echo detect > $CONN/status; sleep 2
    rm -f "$B/busy"
    wait_sf
}

# Composer and DisplayManager (DeX sizes its desktop from it) both get the mode, then reconnect.
apply() {
    wasdex=0; dex && wasdex=1
    setprop $PROP "$MODE:1"
    dm=$(dumpsys display 2>/dev/null | grep -F "uniqueId \"local:$(sf_id)\"" | sed -n 's/.*mBaseDisplayInfo=DisplayInfo{[^,]*, displayId \([0-9]*\).*/\1/p' | head -n 1)
    [ -n "$dm" ] && cmd display set-user-preferred-display-mode 1920 1080 "$HZ" "$dm" >/dev/null 2>&1
    log "reconnecting for $MODE (was $(active))"
    reconnect
    # DeX sometimes leaves a quickly reconnected display in mirroring; one more reconnect fixes it.
    if [ "$wasdex" = 1 ]; then
        i=0; until dex || [ "$i" -ge 12 ]; do sleep 2; i=$((i + 1)); done
        dex || { log "DeX did not come back; reconnecting once more"; reconnect; }
    fi
}

pace() {
    s=$(sf_id); [ -n "$s" ] || return
    p=$(dumpsys SurfaceFlinger --scheduler 2>/dev/null | sed -n 's/^ *pacesetterDisplayId=\([0-9]*\).*/\1/p' | head -n 1)
    [ "$p" = "$s" ] && return
    service call SurfaceFlingerAIDL 84 i64 "$s" >/dev/null 2>&1 && log "apps' frame clock -> glasses"
}

# Bring the connected display to $MODE. $fails stops a mode that never takes from reconnecting forever.
ensure() {
    if [ "$(edid_id)" != "$ID" ]; then
        # Another monitor: leave it alone, in its own default mode.
        if [ -n "$(getprop $PROP)" ]; then
            setprop $PROP ""; log "other monitor $(edid_id): override cleared"
            wait_sf && reconnect
        fi
        return
    fi
    wait_sf || { [ "$fails" = 0 ] && log "connected, but Android has no external display (composer stuck: load root again)"; fails=9; return; }
    if ! offers; then
        highres
        i=0; until offers || [ "$i" -ge 10 ]; do sleep 2; i=$((i + 1)); done
    fi
    # Not offered (ultrawide or another glasses mode): the override matches nothing and is ignored.
    [ "$(getprop $PROP)" = "$MODE:1" ] || setprop $PROP "$MODE:1"
    if offers && [ "$(active)" != "$MODE" ] && [ "$fails" -lt 2 ]; then
        apply
        [ "$(active)" = "$MODE" ] && log "now $MODE" || { fails=$((fails + 1)); log "still $(active) (attempt $fails)"; }
    fi
    sleep 5
    pace
}

watch() {
    old=$(cat "$B/pid" 2>/dev/null)
    [ -n "$old" ] && kill -0 "$old" 2>/dev/null && grep -q xreal.sh "/proc/$old/cmdline" 2>/dev/null && exit 0
    echo $$ > "$B/pid"
    tail -n 200 "$B/log" > "$B/log.t" 2>/dev/null && mv -f "$B/log.t" "$B/log"
    rm -f "$B/busy"
    i=0; until [ "$(getprop sys.boot_completed)" = 1 ] || [ "$i" -ge 150 ]; do sleep 2; i=$((i + 1)); done
    sleep 8
    setprop $PROP "$MODE:1"
    highres
    prev=""; gone=0; tick=0; fails=0
    while [ "$(cat "$B/pid" 2>/dev/null)" = $$ ]; do
        st=$(cat $CONN/status 2>/dev/null)
        if [ "$st" = connected ]; then
            if [ "$prev" != connected ]; then
                gone=0; tick=0; fails=0
                ensure
            elif [ $((tick % 10)) = 9 ]; then
                ensure          # every 30 s: a missed reconnect, a lost pacesetter
            fi
            tick=$((tick + 1))
        elif [ ! -f "$B/busy" ]; then
            # The glasses switch their own modes by dropping the link for a few seconds:
            # only 8 s without them counts as unplugged.
            [ "$prev" = connected ] && { gone=1; t0=$(up); }
            if [ "$gone" = 1 ] && [ $(($(up) - t0)) -ge 8 ]; then
                gone=0
                service call SurfaceFlingerAIDL 85 >/dev/null 2>&1
                log "unplugged; apps' frame clock back to the phone"
            fi
        fi
        prev=$st
        sleep 3
    done
}

case "$1" in
    watch) watch ;;
    hz)
        case "$2" in 60|90|120) ;; *) echo "use: xreal.sh hz 60|90|120"; exit 1 ;; esac
        echo "$2" > "$B/hz"; HZ=$2; MODE=1920:1080:$HZ; fails=0
        log "refresh rate set to $HZ Hz"
        connected && ensure
        echo "ok: $(active)" ;;
    status)
        echo "connected=$(cat $CONN/status 2>/dev/null) monitor=$(edid_id)"
        echo "wanted=$MODE active=$(active) offered=$(offered | tr '\n' ' ')"
        echo "override=$(getprop $PROP) dex=$(dex && echo 1 || echo 0) filter_node=$(cat /sys/class/dp_sec/dex 2>/dev/null)"
        s=$(sf_id); p=$(dumpsys SurfaceFlinger --scheduler 2>/dev/null | sed -n 's/^ *pacesetterDisplayId=\([0-9]*\).*/\1/p' | head -n 1)
        [ -n "$s" ] && [ "$p" = "$s" ] && echo "apps_clock=glasses" || echo "apps_clock=phone" ;;
    *) echo "use: xreal.sh status | hz 60|90|120" ;;
esac
