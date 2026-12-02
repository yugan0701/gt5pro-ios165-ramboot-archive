#!/bin/bash
grep -n -A55 -B8 'glink_offer' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -180
