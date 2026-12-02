#!/bin/bash
grep -an 'step_apr\|step_battmgr\|STEPS\|battmgr_start\|step ==' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | tail -60
