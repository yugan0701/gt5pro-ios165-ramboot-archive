#!/bin/bash
# GT5 Pro display fixes:
#   1. Port the Meizu21 (same SM8650 / DSI0@0xae94000) AppleARMBacklight
#      service so backboardd's brightness slider actually drives the panel.
#   2. Wire the two IOUserClient hooks (conforms + setProperties permission).
# Source files are backed up with a timestamp before editing.
set -euo pipefail
K=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2
FB="$K/iokit/Kernel/MiniIOMobileFramebuffer.cpp"
UC="$K/iokit/Kernel/IOUserClient.cpp"
INC=/mnt/c/gt5boot/giulia_backlight.inc
TS=$(date +%s)
cp -a "$FB" "$FB.bak.bl.$TS"
cp -a "$UC" "$UC.bak.bl.$TS"
echo "backups: $FB.bak.bl.$TS , $UC.bak.bl.$TS"

python3 - "$FB" "$UC" "$INC" <<'PY'
import sys, re
fb, uc, inc = sys.argv[1], sys.argv[2], sys.argv[3]

# ---------- 1. framebuffer: includes, forward decl, start hook, driver body ----------
s = open(fb).read()

if 'giulia_backlight_start' in s:
    print('FB already patched; skipping')
else:
    # extra IOKit headers required by the backlight service
    anchor = '#include <IOKit/IOBufferMemoryDescriptor.h>\n'
    assert anchor in s, 'fb include anchor missing'
    s = s.replace(anchor, anchor +
        '#include <IOKit/IOWorkLoop.h>\n'
        '#include <IOKit/IOTimerEventSource.h>\n'
        '#include <IOKit/IOMemoryDescriptor.h>\n', 1)

    # forward declaration before the enum of selectors
    anchor2 = '/* IOConnectCallMethod selectors of the framebuffer user client (iOS 16.5) */\n'
    assert anchor2 in s, 'fb enum anchor missing'
    s = s.replace(anchor2,
        'extern "C" void giulia_backlight_start(IOService *provider);\n\n' + anchor2, 1)

    # start hook: bring up the backlight service once the framebuffer is registered
    anchor3 = '\tsetName("disp0");\n\tregisterService();\n\treturn true;\n'
    assert anchor3 in s, 'fb start anchor missing'
    s = s.replace(anchor3,
        '\tsetName("disp0");\n\tregisterService();\n'
        '\tgiulia_backlight_start(this);\n'
        '\treturn true;\n', 1)

    # append the driver body
    body = open(inc).read()
    s = s.rstrip() + '\n\n/* ===== GT5 Pro backlight service (appended) ===== */\n' + body
    open(fb,'w').write(s)
    print('FB patched: includes + forward decl + start hook + driver body')

# ---------- 2. IOUserClient: conforms + setProperties hooks ----------
s = open(uc).read()
if 'giulia_backlight_conforms' in s:
    print('IOUserClient already patched; skipping')
else:
    # extern declarations before is_io_object_conforms_to
    anchor = '/* Routine io_object_conforms_to */\n'
    assert anchor in s, 'UC conforms anchor missing'
    s = s.replace(anchor,
        'extern "C" bool giulia_backlight_conforms(const OSObject *, const char *);\n'
        'extern "C" bool giulia_backlight_allows_properties(IORegistryEntry *, OSObject *);\n\n' + anchor, 1)

    # conforms hook
    anchor2 = '\t*conforms = (NULL != object->metaCast( className ));\n\n\treturn kIOReturnSuccess;\n'
    assert anchor2 in s, 'UC conforms body anchor missing'
    s = s.replace(anchor2,
        '\t*conforms = (NULL != object->metaCast( className ));\n'
        '\tif (!*conforms) *conforms = giulia_backlight_conforms(object, className);\n\n'
        '\treturn kIOReturnSuccess;\n', 1)

    # setProperties permission hook (inside CONFIG_MACF branch)
    anchor3 = '''\t\telse if (0 != mac_iokit_check_set_properties(kauth_cred_get(),
\t\t    registry_entry, obj)) {
\t\t\tres = kIOReturnNotPermitted;
\t\t}
'''
    assert anchor3 in s, 'UC setProperties anchor missing'
    s = s.replace(anchor3,
        '''\t\telse if (0 != mac_iokit_check_set_properties(kauth_cred_get(),
\t\t    registry_entry, obj)
\t\t    && !giulia_backlight_allows_properties(entry, obj)) {
\t\t\tres = kIOReturnNotPermitted;
\t\t}
''', 1)
    open(uc,'w').write(s)
    print('IOUserClient patched: conforms + setProperties hooks')
PY

echo "=== verify ==="
grep -n "giulia_backlight" "$K/iokit/Kernel/MiniIOMobileFramebuffer.cpp" | head -10
grep -n "giulia_backlight" "$K/iokit/Kernel/IOUserClient.cpp" | head -10
echo PATCH_DISPLAY_BACKLIGHT_OK
