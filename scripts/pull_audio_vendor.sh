#!/bin/bash
ADB=/usr/local/bin/adb
OUT=/mnt/c/gt5boot/GT5Pro-IMG/audio-vendor
mkdir -p "$OUT"
$ADB root >/dev/null 2>&1 || true
sleep 2
echo '=== props ==='
$ADB shell getprop ro.boot.sku 2>/dev/null || true
$ADB shell getprop ro.product.model 2>/dev/null || true
$ADB shell getprop ro.hardware.audio 2>/dev/null || true
echo '=== firmware image after root ==='
$ADB shell 'ls /vendor/firmware_mnt/image 2>/dev/null | grep -iE "wsa|wcd|acdb|audio|cirrus|cs35"' | head -100 || true
echo '=== pull ==='
for f in \
  /vendor/etc/acdbdata/pineapple_mtp/MTP_acdb_cal.acdb \
  /vendor/etc/acdbdata/pineapple_mtp/MTP_workspaceFileXml.qwsp \
  /vendor/etc/acdbdata/pineapple_qrd/QRD_acdb_cal.acdb \
  /vendor/etc/acdbdata/pineapple_qrd/QRD_workspaceFileXml.qwsp \
  /vendor/etc/acdbdata/cliffs_mtp_wsa883x_cliffs7/MTP_cliffs7_acdb_cal.acdb \
  /vendor/etc/acdbdata/cliffs_mtp_wsa883x_cliffs7/MTP_cliffs7_workspaceFileXml.qwsp \
  /vendor/etc/audio/sku_pineapple/mixer_paths_pineapple_mtp.xml \
  /vendor/etc/audio/sku_pineapple/resourcemanager_pineapple_mtp.xml \
  /vendor/etc/audio/sku_pineapple/audio_policy_configuration.xml \
  /vendor/etc/audio_policy_configuration.xml ; do
  n=$(echo "$f" | tr '/' '_')
  $ADB pull "$f" "$OUT/$n" 2>&1 | tail -1 || true
done
ls -lh "$OUT" | tail -20
echo PULL_DONE
