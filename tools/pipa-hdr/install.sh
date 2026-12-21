#!/bin/bash
# 安装 / 校验 / 卸载 pipa HDR composer 模块（直推 /data/adb/modules，不写分区）
#
#   PIPA_ADB=/path/to/adb PIPA_SERIAL=<serial> ./install.sh [install|verify|uninstall]
set -euo pipefail
cd "$(dirname "$0")"

adb=${PIPA_ADB:-adb}
serial=${PIPA_SERIAL:-}
id=pipa_hdr_composer
dir=/data/adb/modules/$id
A() { if [ -n "$serial" ]; then "$adb" -s "$serial" "$@"; else "$adb" "$@"; fi; }
R() { A shell "su -c \"$1\"" || true; }

case "${1:-install}" in
install)
  A wait-for-device
  T=/data/local/tmp/$id
  # shell 用户要能写入，落地后再交回 root
  R "rm -rf $T; mkdir -p $T; chmod 777 $T"
  A push module/. "$T/" >/dev/null
  R "mkdir -p $dir; cp -a $T/. $dir/; rm -rf $T; \
     chown -R 0:0 $dir; chmod 644 $dir/module.prop; chmod 755 $dir/*.sh; \
     rm -f $dir/disable $dir/remove; ls -l $dir"
  echo "-> rebooting"
  R "reboot"
  A wait-for-device
  sleep 60
  exec "$0" verify
  ;;
verify)
  echo "== props =="
  A shell 'su -c "getprop | grep hwc.drm"'
  echo "== module stage logs =="
  R "cat $dir/early.log $dir/late.log"
  echo "== SurfaceFlinger =="
  A shell 'su -c "dumpsys SurfaceFlinger | grep -A8 \"color modes\" | head -10"'
  A shell 'su -c "dumpsys SurfaceFlinger | grep -m1 HWC.Support"'
  A shell 'su -c "dumpsys SurfaceFlinger | grep -m1 activeMode"'
  ;;
uninstall)
  R "rm -rf $dir"
  echo "-> rebooting"
  R "reboot"
  ;;
*)
  echo "usage: $0 [install|verify|uninstall]" >&2
  exit 2
  ;;
esac
