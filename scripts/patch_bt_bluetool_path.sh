#!/bin/bash
# GT5BT_D267: redirect BlueTool's /etc/bluetool/<...>.script lookups to
# /redwood/etc/bluetool/... (root.apfs, md1), because the runtime root is
# md0 (system.apfs) whose /etc/bluetool does not exist and cannot be repacked.
#
# BlueTool checks the script with stat() (-> fstatat_internal) then opens it
# with fopen() (-> openat_internal). Both must redirect for pid comm "BlueTool".
set -euo pipefail
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/vfs/vfs_syscalls.c
cp -a "$F" "$F.bak.btpath.$(date +%s)"

python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()

# --- 1) fstatat_internal: redirect stat("/etc/bluetool/...") ---
fstat_anchor = '''\tfollow = (flag & (AT_SYMLINK_NOFOLLOW | AT_SYMLINK_NOFOLLOW_ANY)) ? NOFOLLOW : FOLLOW;
\tNDINIT(&nd, LOOKUP, OP_GETATTR, follow | AUDITVNPATH1,
\t    segflg, path, ctx);
'''
fstat_insert = '''\tfollow = (flag & (AT_SYMLINK_NOFOLLOW | AT_SYMLINK_NOFOLLOW_ANY)) ? NOFOLLOW : FOLLOW;

\t{
\t\tint did_redir = 0;
\t\t/* GT5BT_D267: BlueTool stats /etc/bluetool/<platform>.boot.script,
\t\t * but that dir lives in root.apfs mounted at /redwood, not md0. */
\t\tif (segflg == UIO_USERSPACE && path != USER_ADDR_NULL) {
\t\t\tproc_t bp = vfs_context_proc(ctx);
\t\t\tif (bp && !strncmp(bp->p_comm, "BlueTool", 8)) {
\t\t\t\tchar bpath[128];
\t\t\t\tsize_t blen = 0;
\t\t\t\tstatic const char prefix[] = "/etc/bluetool/";
\t\t\t\tstatic const char redir[] = "/redwood/etc/bluetool/";
\t\t\t\tif (copyinstr(path, bpath, sizeof(bpath), &blen) == 0 &&
\t\t\t\t    blen > sizeof(prefix) - 1 && !strncmp(bpath, prefix, sizeof(prefix) - 1)) {
\t\t\t\t\tchar npath[160];
\t\t\t\t\tsnprintf(npath, sizeof(npath), "%s%s", redir, bpath + sizeof(prefix) - 1);
\t\t\t\t\tprintf("GT5BT D267: BlueTool stat %s -> %s\\n", bpath, npath);
\t\t\t\t\tNDINIT(&nd, LOOKUP, OP_GETATTR, follow | AUDITVNPATH1,
\t\t\t\t\t    UIO_SYSSPACE, CAST_USER_ADDR_T(npath), ctx);
\t\t\t\t\tdid_redir = 1;
\t\t\t\t}
\t\t\t}
\t\t}
\t\tif (!did_redir) {
\t\t\tNDINIT(&nd, LOOKUP, OP_GETATTR, follow | AUDITVNPATH1,
\t\t\t    segflg, path, ctx);
\t\t}
\t}
'''
assert fstat_anchor in s, 'fstat anchor not found'
s = s.replace(fstat_anchor, fstat_insert, 1)

# --- 2) openat_internal: inside the existing D264 proc check, add bluetool redirect ---
open_anchor = '''\t\tif (mp && (!strncmp(mp->p_comm, "BlueTool", 8) || !strncmp(mp->p_comm, "bluetoothd", 10))) {
\t\t\tchar mpath[64];
\t\t\tsize_t mlen = 0;
\t\t\tstatic const char sysver[] = "/System/Library/CoreServices/SystemVersion.plist";
'''
open_insert = '''\t\tif (mp && (!strncmp(mp->p_comm, "BlueTool", 8) || !strncmp(mp->p_comm, "bluetoothd", 10))) {
\t\t\tchar mpath[128];
\t\t\tsize_t mlen = 0;
\t\t\t/* GT5BT_D267: redirect /etc/bluetool/... open to /redwood */
\t\t\tif (!strncmp(mp->p_comm, "BlueTool", 8) && path != USER_ADDR_NULL) {
\t\t\t\tstatic const char bprefix[] = "/etc/bluetool/";
\t\t\t\tstatic const char bredir[] = "/redwood/etc/bluetool/";
\t\t\t\tif (copyinstr(path, mpath, sizeof(mpath), &mlen) == 0 &&
\t\t\t\t    mlen > sizeof(bprefix) - 1 && !strncmp(mpath, bprefix, sizeof(bprefix) - 1)) {
\t\t\t\t\tchar npath[160];
\t\t\t\t\tsnprintf(npath, sizeof(npath), "%s%s", bredir, mpath + sizeof(bprefix) - 1);
\t\t\t\t\tprintf("GT5BT D267: BlueTool open %s -> %s\\n", mpath, npath);
\t\t\t\t\tNDINIT(ndp, LOOKUP, OP_OPEN, FOLLOW | AUDITVNPATH1,
\t\t\t\t\t    UIO_SYSSPACE, CAST_USER_ADDR_T(npath), ctx);
\t\t\t\t\terror = open1at(ctx, ndp, flags, vap, NULL, NULL, retval, fd, AUTH_OPEN_NOAUTHFD);
\t\t\t\t\tkfree_type(typeof(*__open_data), __open_data);
\t\t\t\t\treturn error;
\t\t\t\t}
\t\t\t}
\t\t\tstatic const char sysver[] = "/System/Library/CoreServices/SystemVersion.plist";
'''
assert open_anchor in s, 'open anchor not found'
s = s.replace(open_anchor, open_insert, 1)

open(p, 'w', encoding='utf-8').write(s)
print('patched', p)
PY

grep -n 'GT5BT_D267' "$F" | head
echo "BT_PATH_PATCH_OK"
