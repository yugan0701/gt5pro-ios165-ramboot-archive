#!/bin/bash
grep -n -A18 -B12 'request_granted\|INTENT_GRANTED\|INTENT_REQUEST' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -260
