#!/usr/bin/env python3
"""Convert key step_firmware/image_file printf diagnostics to tell() so they reach the loader log."""
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(p).read()

# image_file() "no fw" message -> tell (this is THE likely step2 failure)
old = '\tprintf("adsp: %u: no fw/%s in the small image nor on the root: put the phone\'s /vendor/firmware_mnt/image/%s into "'
new = '\ttell("adsp: %u: no fw/%s in the small image nor on the root: put the phone\'s /vendor/firmware_mnt/image/%s into "'
assert old in s, "no-fw printf not found"
s = s.replace(old, new, 1)

# step_firmware header sanity failures -> tell
for frag in [
    'printf("adsp: %u: fw/adsp.mdt is not such a header',
    'printf("adsp: %u: segment %u (%#x, %#x bytes) is not within the DSP\'s memory',
    'printf("adsp: %u: fw/%s has %llu bytes, the header says %u',
    'printf("adsp: %u: not what TrustZone takes:',
    'printf("adsp: %u: the image is whole',
]:
    if frag in s:
        s = s.replace(frag, frag.replace("printf(", "tell("), 1)
        print("converted:", frag[:55])
    else:
        print("WARN not found:", frag[:55])

open(p, "w").write(s)
print("DIAG_PATCHED")
