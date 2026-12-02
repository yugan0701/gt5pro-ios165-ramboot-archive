#!/usr/bin/env python3
import sys

d = open("/root/gt5pro-build/refs/HackiOS-Ace5/out/giulia-kernel/loader.efi", "rb").read()
for s in [b"battery raw:", b"battery: ChargerEx=", b"Keep the cache live", b"transfer list is idle"]:
    print("%-28s %s" % (s.decode(), s in d))
print("loader_bytes", len(d))

# cmdline in payload
p = open("/mnt/c/gt5boot/run-payload.display.final.bin", "rb").read()
for s in [b"battery=1", b"battery_shared_pa", b"fb_gpu=1"]:
    print("payload %-20s %s" % (s.decode(), s in p))
print("payload_bytes", len(p))
