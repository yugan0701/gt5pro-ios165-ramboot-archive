#!/bin/bash
# GT5BT_IOSERVICE: bluetoothd 用 IOServiceNameMatching("marconi-bt"/"bluetooth")
# 在 IOService 平面找服务对象，再读它的 local-mac-address。只在 IODeviceTree
# 里放节点不够（真机日志里节点 !registered !matched）。这里在 Ace5 内核中
# 发布两个已注册的同名 IOService，携带魅族21 D248 的蓝牙地址。
set -e
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/ace5_bt.cpp
cp -a "$F" "$F.bak.ioservice.$(date +%s)"
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p,encoding='utf-8').read()
if 'GT5BT_IOSERVICE' in s:
    print('already patched')
    sys.exit(0)
anchor='''extern "C" int ace5_bt_start(void)
{
    meizu_bt_boot();
    return 0;
}
'''
assert anchor in s, 'anchor not found'
insert='''/* GT5BT_IOSERVICE: iOS 16.5 bluetoothd resolves its local MAC with
 * IOServiceNameMatching("marconi-bt"/"bluetooth") followed by
 * IORegistryEntrySearchCFProperty(..., "IODeviceTree", "local-mac-address", ...).
 * A DT-only node is not published in the IOService plane, so publish small
 * registered IOService objects under the platform expert with those names and
 * the meizu21 D248 local address. */
static void ace5_bt_publish_local_address(void)
{
    IOService *platform = (IOService *) IOService::getPlatform();
    static const uint8_t bt_addr[6] = { 0x02, 0x4d, 0x5a, 0x21, 0x00, 0x01 };
    static const char *const names[2] = { "marconi-bt", "bluetooth" };

    if (platform == NULL) {
        IOLog("ACE5 BT: no platform for IOService publication\\n");
        return;
    }
    for (unsigned i = 0; i < 2; ++i) {
        IOService *service = OSTypeAlloc(IOService);
        OSData *mac = OSData::withBytes(bt_addr, sizeof(bt_addr));

        if (service == NULL || mac == NULL || !service->init()) {
            if (mac != NULL) mac->release();
            if (service != NULL) service->release();
            IOLog("ACE5 BT: cannot allocate service %s\\n", names[i]);
            continue;
        }
        service->setProperty("local-mac-address", mac);
        service->setProperty("device_type", "bluetooth");
        service->setProperty("compatible", "bluetooth,wcn7850");
        mac->release();

        if (!service->attach(platform)) {
            service->release();
            IOLog("ACE5 BT: cannot attach service %s\\n", names[i]);
            continue;
        }
        service->setName(names[i]);
        if (!service->start(platform)) {
            service->detach(platform);
            service->release();
            IOLog("ACE5 BT: service %s did not start\\n", names[i]);
            continue;
        }
        service->registerService();
        IOLog("ACE5 BT: published IOService '%s' local-mac-address 02:4d:5a:21:00:01\\n", names[i]);
        /* Intentionally keep the registry reference: bluetoothd looks this up later. */
    }
}

extern "C" int ace5_bt_start(void)
{
    ace5_bt_publish_local_address();
    meizu_bt_boot();
    return 0;
}
'''
s=s.replace(anchor,insert,1)
open(p,'w',encoding='utf-8').write(s)
print('patched',p)
PY
grep -n "GT5BT_IOSERVICE\|published IOService\|ace5_bt_publish_local_address" "$F"
echo "IOSERVICE_PATCH_OK"
