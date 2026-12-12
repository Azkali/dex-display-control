#!/system/bin/sh
p=$(cat /data/adb/xreal-display/pid 2>/dev/null)
[ -n "$p" ] && kill "$p" 2>/dev/null
setprop vendor.display.hdmi_cfg_idx ""
service call SurfaceFlingerAIDL 85 >/dev/null 2>&1
rm -rf /data/adb/xreal-display
