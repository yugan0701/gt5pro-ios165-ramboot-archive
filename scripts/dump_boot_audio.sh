#!/bin/bash
python3 /mnt/c/gt5boot/extract_boot_dtb.py /mnt/c/gt5boot/boot.img /tmp/gt5-boot.dtb
dtc -I dtb -O dts -o /tmp/gt5-boot.dts /tmp/gt5-boot.dtb
echo '--- interface hits ---'
grep -inE 'wsa884|wsa883|wcd939|soundwire|swr|mi2s|tdm-audio-intf|wsa-max-devs|pineapple' /tmp/gt5-boot.dts | head -200
echo '--- sound card ---'
grep -n -A40 'qcom,pineapple-asoc-snd\|asoc-snd-card' /tmp/gt5-boot.dts | head -160
