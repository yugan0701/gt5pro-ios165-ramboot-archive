#!/bin/bash
grep -rn 'CHANNEL_PMIC\|CHANNEL_APR\|CHANNEL_QRTR\|define CHANNELS' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/ 2>/dev/null | head -40
