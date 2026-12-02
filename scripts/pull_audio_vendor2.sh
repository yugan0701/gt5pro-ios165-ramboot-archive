#!/bin/bash
ADB=/usr/local/bin/adb
DST='C:/gt5boot/GT5Pro-IMG/audio-vendor'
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
  n=$(echo "$f" | sed 's#^/##; s#/#_#g')
  $ADB pull "$f" "$DST/$n" 2>&1 | tail -1
done
ls -lh /mnt/c/gt5boot/GT5Pro-IMG/audio-vendor
echo PULL_DONE
