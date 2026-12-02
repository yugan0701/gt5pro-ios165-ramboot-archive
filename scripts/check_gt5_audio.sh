#!/bin/bash
dtc -I dtb -O dts -o /tmp/gt5-audio.dts /mnt/c/gt5boot/GT5Pro-IMG/vendor_dtb_a.dtb
echo '--- amp/codec/interface hits ---'
grep -inE 'cs35l|wsa884|wcd939|tdm-audio-intf|wsa-max-devs|mi2s|soundwire|swr' /tmp/gt5-audio.dts | head -120
echo '--- sound card nodes ---'
grep -n -A20 'qcom,pineapple-asoc-snd\|asoc-snd-card' /tmp/gt5-audio.dts | head -120
