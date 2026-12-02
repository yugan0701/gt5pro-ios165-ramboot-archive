#!/usr/bin/env python3
# Parse ARM64 ADR literal + parse Mach-O to resolve MG* key strings.
import struct, subprocess, re

BINARY = '/root/gt5pro-build/refs/HackiOS-Ace5/ios165/rootfs/usr/libexec/backboardd'
data = open(BINARY, 'rb').read()

# Mach-O arm64: find __cstring and __text file offsets via otool-like parsing
# Use llvm-objdump section headers.
out = subprocess.check_output(['llvm-objdump-18','--macho','--section-headers',BINARY], stderr=subprocess.STDOUT).decode()
print(out[:2500])
