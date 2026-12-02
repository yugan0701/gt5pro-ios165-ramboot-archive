# GT5 Pro / RMX3888 — RAM boot iOS 16.5 交付归档

本归档是 realme GT5 Pro（RMX3888，pineapple）RAM boot iOS 16.5 项目的交付快照，整理日期 **2026-12-03**。

## 当前交付基线

| 文件 | SHA256 | 说明 |
|---|---|---|
| `firmware/boot.img` | `2a1e89ddd20e3f45fb7b96267b85d657b9d2d83217d7e043f2132b19bde536b9` | 交付 boot，D22AP/iPhone10,3（身份伪装已移除） |
| `payload/run-payload.battmgr.bin` | `52a2818e7676f575f000c476113d01ad58413194b6015f2ac3d1d2a3a6b7a7ce` | 交付 payload（仅本地归档，**不发布**）：`ca_vbl=1 fb_gpu=1 adsp=1 battmgr=2 fb_hz=144` |

- 帧率：峰值 132fps（D22AP）；交付验证轮峰值 113fps。120fps 突破来自 boot-arg `ca_vbl=1` + `fb_gpu=1`，不依赖机型身份伪装。
- 电量：Android 真值 ↔ battmgr property 31 ↔ iOS SOC 实时一致（双电芯，1% 精度）。
- 身份：iPhone14,3/D64AP 伪装已核实与帧率无关并从交付移除，旧 boot 存于 `payload/boot.img.iphone143.spoof.disabled`。
- 显示 / 按键 / WiFi / 蓝牙 / CPU 调频 / 设置页 均已端到端跑机验证。

## 目录结构

- `docs/` — README-修复总览、物理出声图栈方案、GPU/显示进度存档、WiFi 验证报告。
- `firmware/` — 交付 boot.img、boot.json / boot.battery.json、BootShim。
- `scripts/` — 全部构建、补丁、跑机、诊断脚本（270 个）。
- `logs/` — 各模块代表性验证日志 + 全部 run 记录（57 个）。
- `payload/` — **本地留档，已在 `.gitignore` 中排除，不会发布到 GitHub**。
- `SHA256SUMS.txt` — 发布内容的校验清单（`payload/` 除外）。
- `SHA256SUMS.local-only.txt` — 仅本地 payload 校验清单（在 `payload/` 内，同样不发布）。

## 发布范围

GitHub 公开仓库只包含 `docs/`、`firmware/`、`scripts/`、`logs/`、`README.md`、`.gitignore`、`SHA256SUMS.txt`。任何 payload 二进制文件（`run-payload*.bin`、`boot.img.iphone143.spoof.disabled`）均保留在本地归档，不推送到远端。

## 复现说明

脚本多为在 WSL Ubuntu-24.04 下运行，构建源码树位于 `/root/gt5pro-build/refs/`，工具链 `adb`/`fastboot` 在 `/usr/local/bin/`。真机跑机流程见 `docs/README-修复总览.md` 第 1 节与 `logs/final-run.delivery.nospoof.log`。

## 发布状态（2026-12-03 01:55）

本地归档与 Git 仓库已就绪：commit `71126a24c649515e8d05be56b40167c715fd904b`，分支 `master`，工作区干净，共 339 个受控文件（payload 已排除）。

GitHub 连接器已连接，但其工具未注入本次会话的工具索引，重新授权后仍无法调用；因此远端仓库创建与推送尚未完成。待 GitHub 工具可用后，使用以下命令发布（仓库名 `gt5pro-ios165-ramboot-archive`，公开）：

```bash
cd /mnt/c/gt5boot/archive
git remote add origin https://github.com/<YOUR_USER>/gt5pro-ios165-ramboot-archive.git
git push -u origin master
```

推送前请确认 `.gitignore` 中 `payload/` 仍生效（`git ls-files | grep "^payload/"` 应为空）。
