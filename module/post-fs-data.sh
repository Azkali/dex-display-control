#!/system/bin/sh
# A KernelSU soft reboot (every root load on this phone) restarts SurfaceFlinger but not the display
# composer, and a composer that outlives its SurfaceFlinger ignores new displays. ksud runs this
# between its "stop" and "start", so restarting the composer here gives SurfaceFlinger a fresh one.
# At a normal boot this stage runs before the composer exists, so nothing happens.
SVC=vendor.qti.hardware.display.composer
sf=$(getprop init.svc.surfaceflinger); hwc=$(getprop init.svc.$SVC)
mkdir -p /data/adb/xreal-display
if [ "$sf" != running ] && [ "$hwc" = running ]; then
    stop $SVC
    start $SVC
    i=0; until [ "$(getprop init.svc.$SVC)" = running ] || [ "$i" -ge 20 ]; do sleep 0.5; i=$((i + 1)); done
    r="composer restarted"
else
    r="nothing to do"
fi
echo "$(date '+%F %T') post-fs-data at $(cut -d. -f1 /proc/uptime) s (surfaceflinger=$sf composer=$hwc): $r" >> /data/adb/xreal-display/log
exit 0
