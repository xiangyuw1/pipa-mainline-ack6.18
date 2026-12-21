#!/system/bin/sh
MODDIR=${0%/*}
/system/bin/sh "$MODDIR/apply.sh" late > "$MODDIR/service.err" 2>&1
