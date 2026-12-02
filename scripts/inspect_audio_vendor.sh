#!/bin/bash
ADB=/usr/local/bin/adb
OUT=/mnt/c/gt5boot/GT5Pro-IMG/audio-vendor
mkdir -p "$OUT"
echo '=== pineapple_mtp ==='
$ADB shell 'ls -l /vendor/etc/acdbdata/pineapple_mtp' || true
echo '=== pineapple_qrd ==='
$ADB shell 'ls -l /vendor/etc/acdbdata/pineapple_qrd' || true
echo '=== firmware image (all) ==='
$ADB shell 'ls /vendor/firmware_mnt/image' | head -200 || true
echo '=== vendor lib64 matches ==='
$ADB shell 'ls /vendor/lib64' | grep -iE 'cirrus|wsa|acdb|audioreach|agm|capi' | head -100 || true
echo '=== vendor etc audio files ==='
$ADB shell 'find /vendor/etc -maxdepth 4 -type f' | grep -iE 'acdb|audio|wsa|cal' | head -200 || true
