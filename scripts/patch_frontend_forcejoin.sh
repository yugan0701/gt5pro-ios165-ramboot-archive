#!/bin/bash
# Force a clean full rejoin on every JOIN_REQUEST and add console-visible trace.
set -e
F=/root/gt5pro-build/refs/Ath12kWifi/userspace/nw_supplicant_frontend.c
cp -a "$F" "$F.bak.forcejoin.$(date +%s)"
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p,encoding='utf-8').read()

old='''  if (!ssid || !ssid_length || ssid_length > 32 || password_length > 64 ||
      (password_length && password_length < 8) ||
      (bssid && (bssid_length != ETH_ALEN || is_zero_ether_addr(bssid) || is_multicast_ether_addr(bssid)))) return -1;'''
new='''  fprintf(stderr, "NWJOIN: join() entry ssid_len=%zu pass_len=%zu bssid=%d\\n",
          ssid_length, password_length, bssid ? 1 : 0);
  if (!ssid || !ssid_length || ssid_length > 32 || password_length > 64 ||
      (bssid && (bssid_length != ETH_ALEN || is_zero_ether_addr(bssid) || is_multicast_ether_addr(bssid)))) {
    fprintf(stderr, "NWJOIN: join() reject invalid params\\n");
    return -1;
  }'''
assert old in s, 'join entry anchor missing'
s=s.replace(old,new,1)

old='''  os_snprintf(text, sizeof(text), "SELECT_NETWORK %d", id);
  if (!command(supplicant, text, 0)) return 0;'''
new='''  os_snprintf(text, sizeof(text), "ENABLE_NETWORK %d", id);
  command(supplicant, text, 0);
  os_snprintf(text, sizeof(text), "SELECT_NETWORK %d", id);
  if (!command(supplicant, text, 0)) {
    fprintf(stderr, "NWJOIN: SELECT_NETWORK %d OK key_mgmt=%s\\n", id, key_mgmt);
    return 0;
  }'''
assert old in s, 'select anchor missing'
s=s.replace(old,new,1)

old='''fail:
  forced_memzero(text, sizeof(text));
  os_snprintf(text, sizeof(text), "REMOVE_NETWORK %d", id);
  command(supplicant, text, 0);
  return -1;'''
new='''fail:
  fprintf(stderr, "NWJOIN: join() fail at cmd step\\n");
  forced_memzero(text, sizeof(text));
  os_snprintf(text, sizeof(text), "REMOVE_NETWORK %d", id);
  command(supplicant, text, 0);
  return -1;'''
assert old in s, 'fail anchor missing'
s=s.replace(old,new,1)

old='''  case NW_CONTROL_JOIN_REQUEST: result = join(supplicant, event); break;'''
new='''  case NW_CONTROL_JOIN_REQUEST:
    fprintf(stderr, "NWJOIN: JOIN_REQUEST gen=%llu -> force rejoin\\n",
            (unsigned long long)event->header.generation);
    fixed_command(supplicant, "DISCONNECT");
    result = join(supplicant, event);
    fprintf(stderr, "NWJOIN: JOIN_REQUEST join() -> %d\\n", result);
    break;'''
assert old in s, 'join request anchor missing'
s=s.replace(old,new,1)

open(p,'w',encoding='utf-8').write(s)
print('PATCH_OK')
PY
echo '=== NWJOIN trace sites ==='
grep -n 'NWJOIN' "$F"
