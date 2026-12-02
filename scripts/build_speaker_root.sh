#!/bin/bash
# Rebuild a delivery-compatible root that restores the iOS audio consumer chain:
# settings.v2 baseline + stock com.apple.mediaserverd and com.apple.nanoregistryd
# launchd jobs. Only the speaker/HAL path is re-enabled; no microphone/sensor changes.
set -euo pipefail
A=/root/gt5pro-build/refs/HackiOS-Ace5
L=$A/local
SRC=$L/root-daily.speaker
DEST=$SRC/LaunchDaemons

cd "$A"
python3 userland/mkjobs.py ios165/rootfs "$DEST" com.apple.mediaserverd com.apple.nanoregistryd

cd "$L"
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.speaker.apfs redwood=root-daily.speaker
sha256sum root-daily.speaker.apfs
cp root-daily.speaker.apfs /mnt/c/gt5boot/root.apfs.speaker.v1
sha256sum /mnt/c/gt5boot/root.apfs.speaker.v1
echo SPEAKER_ROOT_OK
