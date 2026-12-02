#!/usr/bin/env python3
"""Apply A2f's unaligned-segment fix (round write/read length up to 8 bytes)."""
import os, time
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
os.system(f"cp -a {p} {p}.pre-align.{int(time.time())}")
s = open(p).read()

old1 = """		if ((image.segment[s].at | image.segment[s].memory_size) & 7) {
			tell("adsp: %u: a segment that does not begin and end at a multiple of eight bytes: not written\\n", step);
			ml_io_unmap((vm_offset_t)dsp_memory, ADSP_MEMORY_SIZE);
			return false;
		}
		for (uint32_t i = 0; i < image.segment[s].memory_size; i += 8) {
			to[i / 8] = segment_word(s, i);
		}"""
new1 = """		if (image.segment[s].at & 7) {
			tell("adsp: %u: a segment does not begin at a multiple of eight bytes: not written\\n", step);
			ml_io_unmap((vm_offset_t)dsp_memory, ADSP_MEMORY_SIZE);
			return false;
		}
		uint32_t rounded = (image.segment[s].memory_size + 7) & ~7u;
		for (uint32_t i = 0; i < rounded; i += 8) {
			to[i / 8] = segment_word(s, i);
		}"""
assert old1 in s, "write block not found"
s = s.replace(old1, new1, 1)

old2 = """		for (uint32_t i = 0; i < image.segment[s].memory_size; i += 8) {
			wrong += from[i / 8] != segment_word(s, i);
		}"""
new2 = """		for (uint32_t i = 0; i < ((image.segment[s].memory_size + 7) & ~7u); i += 8) {
			wrong += from[i / 8] != segment_word(s, i);
		}"""
assert old2 in s, "read-back block not found"
s = s.replace(old2, new2, 1)

open(p, "w").write(s)
print("ALIGNMENT_FIX_APPLIED")
