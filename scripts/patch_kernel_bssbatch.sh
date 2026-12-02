#!/bin/bash
# Kernel side: batch GET_BSS replies into one BSS_BATCH blob attribute.
set -e
F=/root/gt5pro-build/refs/Ath12kWifi/src/nw_cfg80211_control.c
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()

# Insert batch helper + rewrite get_bss. Anchor on the whole get_bss function.
start = s.index("static int get_bss(struct cfg80211_registered_device *rdev,")
end = s.index("\nstatic struct cfg80211_bss *find_bss(", start)
old = s[start:end]

new = r'''/* Pack one BSS into a batch record: u16 rec_len, u16 freq, i32 signal,
 * u32 cap, u16 beacon_int, u32 age, bssid[6], then IE bytes. Native endian
 * is fine: both ends are the same ARM64 build; the wire helpers below keep
 * fields little endian for clarity. Return bytes appended, 0 on skip. */
static size_t bss_record(const struct bss_snapshot *item, u8 *out, size_t room)
{
  struct nw_control_view view;
  if (nw_control_decode(item->bytes, item->length, &view)) return 0;
  size_t ie_len, bssid_len;
  const u8 *ies = nw_control_get(&view, NW_CONTROL_ATTR_IE, &ie_len);
  const u8 *bssid = nw_control_get(&view, NW_CONTROL_ATTR_BSSID, &bssid_len);
  if (!ies || !bssid || bssid_len != ETH_ALEN) return 0;
  u32 freq = 0, signal = 0, cap = 0, beacon = 0, age = 0;
  nw_control_get_u32(&view, NW_CONTROL_ATTR_FREQUENCY, &freq);
  nw_control_get_u32(&view, NW_CONTROL_ATTR_SIGNAL, &signal);
  nw_control_get_u32(&view, NW_CONTROL_ATTR_CAPABILITY, &cap);
  nw_control_get_u32(&view, NW_CONTROL_ATTR_BEACON_INTERVAL, &beacon);
  nw_control_get_u32(&view, NW_CONTROL_ATTR_AGE, &age);
  size_t record = 2 + 2 + 4 + 4 + 2 + 4 + ETH_ALEN + ie_len;
  if (record > 0xffffu || record > room) return 0;
  u8 *p = out;
  p[0] = (u8)record; p[1] = (u8)(record >> 8); p += 2;
  p[0] = (u8)freq; p[1] = (u8)(freq >> 8); p += 2;
  p[0] = (u8)signal; p[1] = (u8)(signal >> 8); p[2] = (u8)(signal >> 16); p[3] = (u8)(signal >> 24); p += 4;
  p[0] = (u8)cap; p[1] = (u8)(cap >> 8); p[2] = (u8)(cap >> 16); p[3] = (u8)(cap >> 24); p += 4;
  p[0] = (u8)beacon; p[1] = (u8)(beacon >> 8); p += 2;
  p[0] = (u8)age; p[1] = (u8)(age >> 8); p[2] = (u8)(age >> 16); p[3] = (u8)(age >> 24); p += 4;
  memcpy(p, bssid, ETH_ALEN); p += ETH_ALEN;
  memcpy(p, ies, ie_len);
  return record;
}

static int get_bss(struct cfg80211_registered_device *rdev, const struct nw_control_view *request, struct nw_control_builder *reply) {
  uint32_t index;
  if (nw_control_get_u32(request, NW_CONTROL_ATTR_BSS_INDEX, &index)) return NW_CONTROL_INVALID;
  if (!index) { int result = snapshot_build(rdev); if (result) return common_error(result); }
  struct bss_snapshot *item = snapshot;
  while (item && index--) item = item->next;

  uint32_t wanted = 0;
  nw_control_get_u32(request, NW_CONTROL_ATTR_BSS_COUNT, &wanted);
  if (wanted > 1) {
    /* One reply carries many BSS records, cutting 0.18 s RPC round trips
     * from ~122 down to a handful inside the 30 s join deadline. */
    u8 *batch = kmalloc(60000u, GFP_ATOMIC);
    if (!batch) return NW_CONTROL_NO_MEMORY;
    size_t used = 0; unsigned added = 0;
    while (item && added < wanted && used + 2048u <= 60000u) {
      size_t n = bss_record(item, batch + used, 60000u - used);
      if (!n) { item = item->next; continue; }
      used += n; added++; item = item->next;
    }
    if (!added) { kfree(batch); return NW_CONTROL_NOT_FOUND; }
    int result = nw_control_put(reply, NW_CONTROL_ATTR_BSS_BATCH, batch, used);
    kfree(batch);
    D220("GET_BSS batch start_count=%u added=%u bytes=%zu\n", added ? 0 : 0, added, used);
    return result ? NW_CONTROL_NO_MEMORY : NW_CONTROL_OK;
  }

  if (!item) { snapshot_free(); return NW_CONTROL_NOT_FOUND; }
  struct nw_control_view view;
  if (nw_control_decode(item->bytes, item->length, &view)) return NW_CONTROL_DRIVER_FAILED;
  for (unsigned attr = 1; attr < NW_CONTROL_ATTR_COUNT; attr++) {
    size_t length; const void *bytes = nw_control_get(&view, attr, &length);
    if (bytes && nw_control_put(reply, attr, bytes, length)) return NW_CONTROL_NO_MEMORY;
  }
  return NW_CONTROL_OK;
}
'''
s = s[:start] + new + s[end:]
open(p,'w').write(s)
print("KERNEL_BSSBATCH_OK")
PY
echo '=== new get_bss + helper ==='
sed -n '158,235p' "$F"
