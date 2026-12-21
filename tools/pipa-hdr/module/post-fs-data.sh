#!/system/bin/sh
MODDIR=${0%/*}
# 早于 class_start hal，让 composer 第一次启动就能读到属性
/system/bin/sh "$MODDIR/apply.sh" early > "$MODDIR/post-fs-data.err" 2>&1
