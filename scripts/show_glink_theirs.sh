#!/bin/bash
grep -n -A20 -B8 'glink_theirs' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -120
