#!/bin/bash
# The installed Pipa HLG Test plays 420 frames without transfer, then 420 with HLG.
set -euo pipefail
adb=${PIPA_ADB:-adb}
if [[ -n ${PIPA_SERIAL:-} ]]; then export ANDROID_SERIAL=$PIPA_SERIAL; fi
[[ ${1:-} =~ ^[0-9]+$ ]] || { echo "usage: $0 MEDIASTORE_VIDEO_ID" >&2; exit 2; }
"$adb" shell am start -W --windowingMode 1 --display 0 -n local.pipa.hlgprobe/.Test \
    -d "content://media/external/video/media/$1" --grant-read-uri-permission
sleep 4
for stage in SDR HLG; do
    echo "== $stage =="
    "$adb" shell 'dumpsys SurfaceFlinger | grep -E "numHdrLayers|dataspace=BT2020|colorMode=|usesClientComposition=" |tail -7 |cut -c1-290
        dumpsys display | grep -E "mHbmData=|mScreenBrightness=|mSdrScreenBrightness=|mHbmMode=|mIsHdrLayerPresent=|mHdrBrightnessData=" |cut -c1-340
        su -c "cat /sys/class/backlight/*/brightness"'
    if [[ $stage == SDR ]]; then sleep 9; fi
done
sleep 11
"$adb" shell 'logcat -d -s HlgTest | grep -E "frame=360|rendered|failed" |tail -4; su -c "cat /sys/class/backlight/*/brightness"'
