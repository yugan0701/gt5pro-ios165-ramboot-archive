# GT5 Pro / RMX3888 — RAM boot iOS 16.5 交付归档

本归档是 realme GT5 Pro（RMX3888，pineapple）RAM boot iOS 16.5 项目的交付快照，整理日期 **2026-12-03**。

## 当前交付基线

| 文件 | SHA256 | 说明 |
|---|---|---|
| `firmware/boot.img` | `2a1e89ddd20e3f45fb7b96267b85d657b9d2d83217d7e043f2132b19bde536b9` | 交付 boot，D22AP/iPhone10,3（身份伪装已移除） |
| `payload/run-payload.battmgr.bin` | `dad1fc5ce89d0ad3f538099511dea7a5b5e7de571326d4ad0b286b8329a64fb6` | 交付 payload（已脱敏后发布）：`ca_vbl=1 fb_gpu=1 adsp=1 battmgr=2 fb_hz=144`；原始 SHA256 `52a2818e…` 的未脱敏二进制仅存仓库外备份 |

- 帧率：峰值 132fps（D22AP）；交付验证轮峰值 113fps。120fps 突破来自 boot-arg `ca_vbl=1` + `fb_gpu=1`，不依赖机型身份伪装。
- 电量：Android 真值 ↔ battmgr property 31 ↔ iOS SOC 实时一致（双电芯，1% 精度）。
- 身份：iPhone14,3/D64AP 伪装已核实与帧率无关并从交付移除，旧 boot 存于 `payload/boot.img.iphone143.spoof.disabled`（已随归档发布）。
- 显示 / 按键 / WiFi / 蓝牙 / CPU 调频 / 设置页 均已端到端跑机验证。

## 目录结构

- `docs/` — README-修复总览、物理出声图栈方案、GPU/显示进度存档、WiFi 验证报告。
- `firmware/` — 交付 boot.img、boot.json / boot.battery.json、BootShim。
- `scripts/` — 全部构建、补丁、跑机、诊断脚本（270 个）。
- `logs/` — 各模块代表性验证日志 + 全部 run 记录（57 个）。
- `payload/` — 交付与历史 payload 二进制；发布前已将内嵌的 WiFi SSID/密码替换为等长占位符（`REDACTED_SSID` / `REDACTED1`），原始未脱敏副本仅存仓库外备份。
- `SHA256SUMS.txt` — 全部发布内容（含 `payload/`）的校验清单。
- `payload/SHA256SUMS.payload.txt` — payload 单独校验清单（脱敏后哈希）。

## 发布范围

GitHub 公开仓库包含 `docs/`、`firmware/`、`scripts/`、`logs/`、`payload/`、`README.md`、`.gitignore`、`SHA256SUMS.txt`。`payload/` 中的二进制已做脱敏处理（等长替换 WiFi SSID/密码，文件大小不变），因此其 SHA256 与最初交付基线不同；未脱敏原件不在版本库内。

## 复现说明

脚本多为在 WSL Ubuntu-24.04 下运行，构建源码树位于 `/root/gt5pro-build/refs/`，工具链 `adb`/`fastboot` 在 `/usr/local/bin/`。真机跑机流程见 `docs/README-修复总览.md` 第 1 节与 `logs/final-run.delivery.nospoof.log`。

## 发布状态（2026-12-03）

已发布到 GitHub 公开仓库：https://github.com/yugan0701/gt5pro-ios165-ramboot-archive ，分支 `master`。

发布范围为 `docs/`、`firmware/`、`scripts/`、`logs/`、`payload/`、`README.md`、`.gitignore`、`SHA256SUMS.txt`。原先被排除的 6 个 payload 文件已脱敏后加入：4 个 `run-payload*.bin` 中的 WiFi SSID/密码被替换为等长占位符，文件大小不变；未脱敏原件仅保存在仓库外备份。

本地仓库已配置 `origin`，后续同步：

```bash
cd /mnt/c/gt5boot/archive
git push
```

校验：`sha256sum -c SHA256SUMS.txt`（在归档根目录执行）；`payload/` 内可单独执行 `sha256sum -c SHA256SUMS.payload.txt`。
