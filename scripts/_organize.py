#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GT5boot 目录整理脚本。
策略：
  1) 最终交付产物 + 最终有效修复脚本 + 报告 + 源码 原位保留（脚本硬编码 /mnt/c/gt5boot/ 路径，不可移动）
  2) 过时文件（中间日志/失败脚本/历史 payload 备份/反汇编临时文件）移入 _archive/ 分类归档（可恢复）
  3) 用法: python3 _organize.py            -> dry-run，只打印计划
           python3 _organize.py --apply     -> 真正执行移动
"""
import os, sys, shutil

BASE = os.path.dirname(os.path.abspath(__file__))
APPLY = '--apply' in sys.argv
ARC = os.path.join(BASE, '_archive')

# ---------- 白名单：原位保留的脚本 ----------
KEEP_SCRIPTS = {
    # 蓝牙最终修复链
    'patch_bt_ioservice.sh', 'inject_securityd.sh', 'inject_bluetool.sh',
    'patch_bt_bluetool_debuglog.sh', 'inject_bluetool_scripts.sh',
    'patch_bluetool_vendor.sh', 'fix_bluetool_path_in_root.sh',
    'patch_bt_bluetool_path.sh', 'build_bt_path.sh', 'build_bt_ioservice.sh',
    'repack_root_bt.sh', 'gen_payload_bt.sh', 'final_run_bt_pathredir.sh',
    'patch_rc_bt_ioreg.sh',
    # 音量键/电源键 v7 驱动最终链
    'redwood_buttons_v7.c', 'patch_buttons_v7.sh', 'build_buttons_v7.sh',
    'gen_payload_buttons_v7.sh', 'final_run_buttons_v7.sh',
    # WiFi 最终链
    'patch_kernel_bssbatch.sh', 'patch_user_bssbatch.sh',
    'patch_frontend_forcejoin.sh', 'patch_sheng_event.sh',
    'patch_setkey_fix.sh', 'gen_payload_xiaomi.sh',
    'final_run_xiaomi2.sh', 'analyze_xiaomi2.sh',
    # CPU/DVFS 最终链
    'patch_cpufreq_giulia.sh', 'patch_cpufreq_governor_tune.sh',
    'patch_cpufreq_log.sh', 'gen_payload_cpufreq_dynamic_final.sh',
    'final_run_cpufreq_dynamic_final.sh',
    # GPU 最终链
    'patch_gpu_meizu_gate.sh', 'patch_gpu_dvm_gate.sh',
    'patch_gpu_smmu_read_barrier.sh', 'gen_payload_gpu_render.sh',
    'final_run_gpu_render.sh',
    # 通用构建/校验
    'build_cred_kernel.sh', 'gen_payload_cred.sh', 'repack_root_freq.sh',
    'verify_kernel.sh', 'sync_cred.sh',
}

# ---------- 白名单：原位保留的日志（各模块最终成功验证） ----------
KEEP_LOGS = {
    'final-join.bt.pathredir.log',   # 蓝牙端到端成功
    'final-join.gpu-render.log',     # GPU 渲染成功
    'final-join.xiaomi2.log',        # WiFi WPA2 成功
    'final-join.cpufreq-dynamic-final.log',  # CPU 动态调频最终
    'final-join.buttons.v7.log',     # 音量键/电源键 v7 成功
    'final-join.buttons.final.log',  # 最终 payload 五大模块全开确认
}

# ---------- 白名单：原位保留的其他文件 ----------
KEEP_FILES = {
    'run-payload.bin', 'root.apfs', 'system.apfs', 'boot.img',
    'giulia-kernel.gz-dtb', 'BootShim.bin', 'BootShim.elf', 'boot.json',
    'WiFi验证报告.md', 'GPU修复进度存档-20261130-1935.md',
    'README-修复总览.md', 'ace5_ath12k_board.c.new',
    '_organize.py',
}
KEEP_DIRS = {'bt-fix-backup', 'gpu-fix-backup', 'wifi-fix-backup', '_archive'}

# 归档分类规则： (目标子目录, 判定函数)
def cat_payload(name):
    return (name.startswith('run-payload.bin.bak') or name.startswith('root.apfs.bak') or
            name.startswith('boot.img.bak') or name == 'run-payload.bin.old' or
            name.startswith('run-payload.buttons') or name.endswith('.bak.pre-buttons'))

def cat_log(name):
    return '.log' in name

def cat_temp(name):
    return name in ('.bttmp',)

def cat_script(name):
    return name.endswith('.sh') or name.endswith('.py') or name.endswith('.ps1')

RULES = [
    ('payload-backups', cat_payload),
    ('temp-analysis',   cat_temp),
    ('old-logs',        cat_log),
    ('obsolete-scripts',cat_script),
]

def classify(name):
    if cat_payload(name): return 'payload-backups'
    if cat_temp(name): return 'temp-analysis'
    if cat_log(name): return 'old-logs'
    if cat_script(name): return 'obsolete-scripts'
    return 'misc'

def main():
    plan = []
    for name in sorted(os.listdir(BASE)):
        path = os.path.join(BASE, name)
        if os.path.isdir(path):
            if name in KEEP_DIRS:
                continue
            # 未列出的目录也归档
            plan.append((name, classify(name), 'dir'))
            continue
        if name in KEEP_FILES:
            continue
        if name in KEEP_SCRIPTS:
            continue
        if name in KEEP_LOGS:
            continue
        plan.append((name, classify(name), 'file'))

    print('=' * 70)
    print('整理计划: %d 项 -> _archive/' % len(plan))
    print('=' * 70)
    from collections import Counter
    cnt = Counter()
    for name, cat, typ in plan:
        cnt[cat] += 1
    for cat, n in cnt.items():
        print('  %-20s %d 项' % (cat, n))
    print('-' * 70)
    for name, cat, typ in plan:
        print('  [%s] %s' % (cat, name))

    if not APPLY:
        print('\n(dry-run，未做任何改动。加 --apply 执行)')
        return

    print('\n>>> 执行归档 ...')
    moved = 0
    for name, cat, typ in plan:
        src = os.path.join(BASE, name)
        dstdir = os.path.join(ARC, cat)
        os.makedirs(dstdir, exist_ok=True)
        dst = os.path.join(dstdir, name)
        if os.path.exists(dst):
            # 避免覆盖，加后缀
            dst = dst + '.dup'
        shutil.move(src, dst)
        moved += 1
    print('>>> 已归档 %d 项到 %s' % (moved, ARC))

if __name__ == '__main__':
    main()
