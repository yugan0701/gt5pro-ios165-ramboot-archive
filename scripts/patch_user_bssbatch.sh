#!/bin/bash
# Userspace: pull BSS results in batches to fit inside the 30 s join deadline.
set -e
F=/root/gt5pro-build/refs/Ath12kWifi/userspace/driver_sheng.c
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()

start = s.index("static struct wpa_scan_results *sheng_scan_results(void *priv)")
end = s.index("\nstatic int sheng_authenticate(", start)
old = s[start:end]

new = r'''/* Append one BSS to the result list. */
static int sheng_add_bss(struct wpa_scan_results *results, const u8 *bssid, const u8 *ies, size_t ie_length,
                         u32 freq, u32 signal, u32 cap, u32 beacon, u32 age)
{
  if (!bssid || !ies || ie_length > 8192) return -1;
  struct wpa_scan_res *entry = os_zalloc(sizeof(*entry) + ie_length);
  if (!entry) return -1;
  os_memcpy(entry->bssid, bssid, ETH_ALEN);
  entry->freq = freq;
  entry->level = (int32_t)signal;
  entry->flags = WPA_SCAN_LEVEL_DBM | WPA_SCAN_NOISE_INVALID;
  entry->caps = cap;
  entry->beacon_int = beacon;
  entry->age = age;
  entry->ie_len = ie_length;
  os_memcpy(entry + 1, ies, ie_length);
  struct wpa_scan_res **updated = os_realloc_array(results->res, results->num + 1, sizeof(*updated));
  if (!updated) { os_free(entry); return -1; }
  results->res = updated; results->res[results->num++] = entry;
  return 0;
}

static struct wpa_scan_results *sheng_scan_results(void *priv)
{
  struct sheng_driver *driver = priv;
  struct wpa_scan_results *results = os_zalloc(sizeof(*results));
  if (!results) return NULL;
  /* The kernel freezes a BSS snapshot until this indexed dump ends. Fetch in
   * batches: one RPC now carries ~32 BSS records instead of a single one, so a
   * 122-entry scan finishes in a handful of round trips inside the join timer. */
  const unsigned BATCH = 32;
  for (unsigned index = 0; index < 4096; ) {
    u8 bytes[96]; struct nw_control_builder b; struct nw_control_view reply;
    if (sheng_begin(driver, &b, bytes, sizeof(bytes), NW_CONTROL_GET_BSS) ||
        nw_control_put_u32(&b, NW_CONTROL_ATTR_BSS_INDEX, index) ||
        nw_control_put_u32(&b, NW_CONTROL_ATTR_BSS_COUNT, BATCH)) goto fail;
    int status = nw_control_client_exchange(driver->client, &b, &reply, 3000);
    if (nw_control_client_has_events(driver->client)) sheng_schedule(driver);
    if (status == NW_CONTROL_NOT_FOUND) return results;
    if (status != NW_CONTROL_OK) {
      if (nw_control_client_failed(driver->client)) eloop_terminate();
      goto fail;
    }
    size_t batch_len; const u8 *batch = nw_control_get(&reply, NW_CONTROL_ATTR_BSS_BATCH, &batch_len);
    if (!batch) { /* Old kernel without batch support: fall back to one record. */
      const u8 *bssid = sheng_span(&reply, NW_CONTROL_ATTR_BSSID, ETH_ALEN);
      size_t ie_length; const void *ies = nw_control_get(&reply, NW_CONTROL_ATTR_IE, &ie_length);
      if (!bssid || !ies || ie_length > 8192) goto fail;
      if (sheng_add_bss(results, bssid, ies, ie_length,
                        sheng_value(&reply, NW_CONTROL_ATTR_FREQUENCY, 0),
                        sheng_value(&reply, NW_CONTROL_ATTR_SIGNAL, 0),
                        sheng_value(&reply, NW_CONTROL_ATTR_CAPABILITY, 0),
                        sheng_value(&reply, NW_CONTROL_ATTR_BEACON_INTERVAL, 0),
                        sheng_value(&reply, NW_CONTROL_ATTR_AGE, 0))) goto fail;
      index++;
      continue;
    }
    size_t off = 0; unsigned added = 0;
    while (off + 24 <= batch_len) {
      unsigned rec = batch[off] | ((unsigned)batch[off + 1] << 8);
      if (rec < 24 || off + rec > batch_len) goto fail;
      const u8 *q = batch + off;
      u32 freq  = q[2]  | ((u32)q[3] << 8);
      u32 sig   = q[4]  | ((u32)q[5] << 8)  | ((u32)q[6] << 16) | ((u32)q[7] << 24);
      u32 cap   = q[8]  | ((u32)q[9] << 8)  | ((u32)q[10] << 16) | ((u32)q[11] << 24);
      u32 beac  = q[12] | ((u32)q[13] << 8);
      u32 age   = q[14] | ((u32)q[15] << 8) | ((u32)q[16] << 16) | ((u32)q[17] << 24);
      const u8 *bssid = q + 18;
      const u8 *ies = q + 24;
      size_t ie_length = rec - 24;
      if (sheng_add_bss(results, bssid, ies, ie_length, freq, sig, cap, beac, age)) goto fail;
      off += rec; added++;
    }
    if (!added) goto fail;
    index += added;
  }
fail:
  wpa_scan_results_free(results);
  return NULL;
}
'''
s = s[:start] + new + s[end:]
open(p,'w').write(s)
print("USER_BSSBATCH_OK")
PY
echo '=== new sheng_scan_results ==='
sed -n '142,240p' "$F"
