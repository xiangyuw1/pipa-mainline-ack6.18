#!/system/bin/sh
# 只允许在 pipa 上安装
[ "$(getprop ro.product.device)" = pipa ] || abort "This package requires pipa"
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/apply.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
