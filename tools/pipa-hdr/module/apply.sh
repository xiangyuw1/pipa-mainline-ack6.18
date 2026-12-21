#!/system/bin/sh
# pipa HDR：注入 composer 需要的两个 vendor 属性。
#
# composer（设备上是 drm_hwcomposer 的厂商分支）在 ResourceManager::Init 里
# 一次性读 enable_color_pipeline / force_p3_support，读不到就把 HDR 与宽色域的
# 查询短路掉。这两个属性不是 persistent 的，所以必须赶在
# vendor.qti.hardware.display.composer 启动之前写好：init 的 post-fs-data 触发
# 早于 class_start hal，因此 early 阶段即可覆盖正常流程。late 阶段兜底——万一
# early 没跑到，或者 composer 抢在前面起来了，补写属性并只重启一次。
set -u
umask 077
cd "${0%/*}" || exit 1
mode=${1:-late}
log=$mode.log

resetprop=/data/adb/ksu/bin/resetprop
[ -x "$resetprop" ] || resetprop=/data/adb/magisk/resetprop

[ "$(getprop ro.product.device)" = pipa ] || exit 0
if [ ! -x "$resetprop" ]; then
    echo "no resetprop found" > "$log"
    exit 1
fi

"$resetprop" vendor.hwc.drm.enable_color_pipeline 1
"$resetprop" vendor.hwc.drm.force_p3_support 1
echo "$mode at $(cut -d' ' -f1 /proc/uptime)s: pipeline=$(getprop vendor.hwc.drm.enable_color_pipeline) p3=$(getprop vendor.hwc.drm.force_p3_support)" > "$log"

if [ "$mode" = early ]; then
    # 记时基准与 /proc/<pid>/stat 第 22 字段同单位（clock ticks，内核 HZ=100）
    awk '{ printf "%d\n", $1 * 100 }' /proc/uptime > started
    exit 0
fi

# late：比较 composer 进程启动时刻与属性写入时刻
[ -f started ] || echo 999999999 > started
marker=$(cat started)
found=0
for pid in $(pidof vendor.qti.hardware.display.composer-service); do
    ticks=$(cut -d' ' -f22 "/proc/$pid/stat" 2>/dev/null)
    [ -n "$ticks" ] || continue
    found=1
    if [ "$ticks" -lt "$marker" ]; then
        echo "late: pid $pid started ($ticks) before props ($marker) -> restart" >> "$log"
        setprop ctl.restart vendor.qti.hardware.display.composer
    else
        echo "late: pid $pid started after props, no restart" >> "$log"
    fi
done
[ "$found" = 1 ] || echo "late: composer not running yet" >> "$log"
