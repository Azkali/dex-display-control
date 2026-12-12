SKIPUNZIP=0
[ "$(getprop ro.product.model)" = SM-F971B ] || ui_print "! Tested only on the Galaxy Z Fold8 (SM-F971B); use at your own risk."
set_perm_recursive "$MODPATH" 0 0 0755 0644
for f in xreal.sh service.sh post-fs-data.sh uninstall.sh; do set_perm "$MODPATH/$f" 0 0 0755; done
