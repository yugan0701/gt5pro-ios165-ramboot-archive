#!/bin/bash
# 修复 SET_KEY DELETE 的 -ENOENT：删除不存在的 key 应幂等成功
# wpa_supplicant 关联后先发 6 个 WPA_ALG_NONE 清 key slot，第一个 -ENOENT 会让
# common_error 返回 status 8，wpa 中止，永远到不了 PTK/GTK 安装 -> 4-way 超时。
set -e
F=/root/gt5pro-build/refs/Ath12kWifi/src/nw_cfg80211_control.c
cp -a "$F" "$F.bak.prefixfix"
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = r'''  if (flags & NW_CONTROL_KEY_DELETE) {
    int r = rdev->ops->del_key ? rdev_del_key(rdev, primary, -1, index, pairwise, address) : -EOPNOTSUPP;
    D220("D220 set_key DELETE idx(%u) pair(%d) cipher(%u) -> %d\n", index, (int)pairwise, cipher, r);
    return r;
  }'''
new = r'''  if (flags & NW_CONTROL_KEY_DELETE) {
    int r = rdev->ops->del_key ? rdev_del_key(rdev, primary, -1, index, pairwise, address) : -EOPNOTSUPP;
    /* wpa_supplicant clears key slots with WPA_ALG_NONE before the 4-way
     * handshake. Deleting a key that was never installed is a normal no-op
     * in nl80211 (mac80211 returns -ENOENT); treat it as success so the
     * handshake can proceed to installing PTK/GTK. */
    if (r == -ENOENT) r = 0;
    D220("D220 set_key DELETE idx(%u) pair(%d) cipher(%u) -> %d (fixed)\n", index, (int)pairwise, cipher, r);
    return r;
  }'''
assert s.count(old) == 1, "delete branch anchor"
open(p, 'w').write(s.replace(old, new, 1))
print("patched: DELETE -ENOENT -> 0")
PY
echo "=== verify ==="
grep -n -A8 "flags & NW_CONTROL_KEY_DELETE" "$F" | head -14
echo "=== sha ==="
sha256sum "$F"
