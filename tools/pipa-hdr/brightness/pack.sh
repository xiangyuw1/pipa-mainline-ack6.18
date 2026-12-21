#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="$PWD/../../../out-pipa/dist/hdr-module"
mkdir -p "$out"
cd module
bash -n customize.sh
zip -q -X -FS -r "$out/pipa-hdr-brightness.zip" module.prop customize.sh post-fs-data.sh system
unzip -t "$out/pipa-hdr-brightness.zip"
