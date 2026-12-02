#!/bin/bash
L=/mnt/c/gt5boot/final-join.xiaomi2.log
[ -f "$L" ] || { echo "NO LOG $L"; exit 1; }
echo "=== log size ==="; wc -c "$L"

echo; echo "=== A. boot-arg / join entry ==="
grep -aE "M4 join test|NWJOIN: join\(\) entry|SELECT_NETWORK 0 OK|ssid='Xiaomi|pass_len" "$L" | head -15

echo; echo "=== B. batch GET_BSS ==="
echo -n "GET_BSS req count: "; grep -ac "supplicant -> module request GET_BSS" "$L"
grep -a "GET_BSS batch" "$L" | head -3
echo -n "wpa BSS adds: "; grep -ac "en0: BSS: Add new id" "$L"
grep -a "BSS: Add new id.*Xiaomi 15 Pro" "$L" | head -5

echo; echo "=== C. target selected + AUTH/ASSOC ==="
grep -aE "selected BSS|Trying to authenticate|Trying to associate|Associated with|ASSOC RX resp" "$L" | head -15

echo; echo "=== D. state machine ==="
grep -a "en0: State:" "$L" | tail -25

echo; echo "=== E. 4-way handshake detail ==="
grep -aE "4-Way Handshake|message [1-4] of 4|WPA: Key negotiation|CTRL-EVENT-CONNECTED|key_info 0x|pre-shared key|EAPOL-Key" "$L" | head -60

echo; echo "=== F. CONNECTED / COMPLETED / DHCP ==="
grep -aE "CTRL-EVENT-CONNECTED|COMPLETED|NW_STA_CONNECTED|join poll state|DHCP|dhcp|configd gets|MiniIONetworkStack" "$L" | tail -30

echo; echo "=== G. errors ==="
grep -aE "4-Way Handshake failed|Wrong password|pre-shared key may be incorrect|Authentication failed|ASSOC.*status_code=[^0]|Deauthenticating" "$L" | head -20
