#!/system/bin/sh
# Start the watcher in its own session; the short wait keeps ksud from taking it down on exit.
setsid sh "${0%/*}/xreal.sh" watch </dev/null >/dev/null 2>&1 &
sleep 1
exit 0
