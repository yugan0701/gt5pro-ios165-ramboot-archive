#!/bin/bash
FW=/root/gt5pro-build/refs/HackiOS-Ace5/local/system-metal.a2d/fw
echo '--- SoundWire / WSA related strings in ADSP image ---'
cat "$FW"/adsp.b* | strings | grep -iE 'soundwire|swr|wsa884|wsa_macro|capi_.*sink|hw_ep' | sort | uniq -c | head -160
