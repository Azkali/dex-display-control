#!/system/bin/sh
# A KernelSU soft reboot (every root load on this phone) restarts SurfaceFlinger but not the display
# composer, and a composer that outlives its SurfaceFlinger ignores new displays. ksud runs this
# between its "stop" and "start", so restarting the composer here gives SurfaceFlinger a fresh one.
# At a normal boot (uptime under 120 s, composer not up yet) it does nothing.
SVC=vendor.qti.hardware.display.composer
up=$(cut -d. -f1 /proc/uptime)
if [ "$up" -gt 120 ] && [ "$(getprop init.svc.surfaceflinger)" != running ] && [ "$(getprop init.svc.$SVC)" = running ]; then
    stop $SVC
    start $SVC
    i=0; until [ "$(getprop init.svc.$SVC)" = running ] || [ "$i" -ge 20 ]; do sleep 0.5; i=$((i + 1)); done
    mkdir -p /data/adb/xreal-display
    echo "$(date '+%F %T') soft reboot: composer restarted" >> /data/adb/xreal-display/log
fi
exit 0
