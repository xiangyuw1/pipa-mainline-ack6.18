#!/bin/bash
# 打包成 KernelSU/Magisk 可刷入的 zip（权限靠本机文件模式带入）
set -euo pipefail
cd "$(dirname "$0")"
out=../../out-pipa/dist/hdr-module
mkdir -p "$out"
chmod 755 module/apply.sh module/post-fs-data.sh module/service.sh module/customize.sh
rm -f "$out/pipa-hdr.zip"
(cd module && zip -q -X -r "$OLDPWD/$out/pipa-hdr.zip" .)
unzip -l "$out/pipa-hdr.zip"
