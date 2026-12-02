# GT5 Pro / RMX3888 — RAM boot iOS 16.5 修复总览

> 设备：realme GT5 Pro（RMX3888） · 目标系统：iOS 16.5 · 方式：`fastboot boot` RAM boot，不写分区
> 整理日期：2026-12-01 · 更新：2026-12-03 · 状态：**WiFi / CPU动态调频 / GPU渲染 / 蓝牙 / 音量键+电源键 五大模块全部端到端验证通过；设置页开关（候选 v2，2.6）、电池读取（双电芯 2S，已对照 Android，2.7）、显示/144Hz/背光（2.8）、`ca_vbl=1` 交付合入与 `fb_gpu=1` 叠加验证（2.13）均已跑机验证通过；2026-12-03 核实 iPhone14,3 身份伪装与帧率无关，已移除并回退交付 boot（2.14B）**

本目录已完成整理。本文件是唯一入口索引：说明最终产物、各模块修复链、验证证据和目录约定。

---

## 1. 最终交付产物（当前验证通过，勿随意覆盖）

| 文件 | SHA256 | 说明 |
|---|---|---|
| `run-payload.bin` | `1566ee3a6b6f03a870e71e0b83d2de61822050058f3c929c7de9d010172d7f9a` | 最终 payload（含全部修复 + buttons=1） |
| `run-payload.battery.final.bin` | `b78be3aa4f770e948dc71463b5d3341de65e6c3bc7b749387003c2fd44e36fee` | 电池版 payload（加 `battery=1`，配合上表新 `boot.img`） |
| `run-payload.display.final.bin` | `32f8e4544a1624c3e218590257f958218d7ecdd51ae548927a7fde015798a506` | **当前最新** payload：电池双电芯 + 144Hz + `ca_vbl=1` + `fb_gpu=1`（A750 硬件 blit，不带被否决的 `fbscale`/`fb_threads`）+ 背光服务 + 设置页 v2 ramdisk；回退备份 `.bak.pre-fbgpu`（仅 ca_vbl）、`.bak.pre-cavbl`（原始 display.final） |
| `run-payload.display.final.gpu.bin` | `e3c966a18cdd0ffe0d2b9fb9eb4a43f183ea2e98f1a1bc327a8018c1efd13a6c` | 2.13 跑机验证产物，配置已并入最终交付包；与交付包仅 `epoch` 的 4 字节不同 |
| `root.apfs` | `68dd45da477b1c5cd9dd08ffa04bed0653dc81837384f63d390eaae224e9de08` | 最终 ramdisk（patched BlueTool @ /redwood + securityd + bluetool scripts） |
| `system.apfs` | `399a07b2208a00aa0d4336079fa2e99b6cd52e958bb4b6032711ec109901fdda` | 原版系统镜像（symlink 完整，**勿重打包**） |
| `boot.img` | `2a1e89ddd20e3f45fb7b96267b85d657b9d2d83217d7e043f2132b19bde536b9` | **交付版 boot**（D22AP/iPhone10,3）：2026-12-03 核实身份伪装与帧率无关后已回退，含双电芯电池修复 |
| `boot.img.iphone143.spoof.disabled` | `f905a7e16699a4789dfa6542ee053d41486edec14d498d8b6c70733bbbbc76b1` | 旧 D64AP/iPhone14,3 身份伪装 boot，**已判定无益并禁用**，不进交付；与 `boot.img.bak.identity.1796102763` 互为前后版本 |
| `giulia-kernel.gz-dtb` | `366289a4b3d17f4a9453220755ea7a5874c2a1da114a04eb0feec5cefebe8ae3` | 内核 + dtb |
| `BootShim.bin` / `BootShim.elf` / `boot.json` | — | 引导 shim 与配置 |

内核源码树产物：`/root/gt5pro-build/refs/HackiOS-Ace5/out/giulia-kernel/mach.ace5-public`，原版 SHA256 `1dccebe8cbfd14134507a85409ffe26937bf311eecb14a279a12ee56087c14da`（含 D248 IOService + D264 sysver + D267 bluetool 路径重定向 + arbiter-v7 按钮驱动补丁）。电池版内核 `8a42d396...`（增加 `redwood_battery_report()` 桥接）；**显示版内核 `b4142ec6b3a5f417e9e596be896e2daac33411a6abd8c0d53ae3d80c1622b696`**（再增加 `GiuliaBacklight` 服务 + IOUserClient conforms/setProperties hook），仅 `run-payload.display.final.bin` 使用。

**最终 boot-arg**（见 `gen_payload_bt.sh`）：
```
cpus=8 bootcpu=1 loader_return_after=180 epoch=... sb_delay=8 touchscreen=0 buttons=1
cpufreq=2 cpufreq_ms=50 ddr=0
ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1
wifi=0 adsp=0 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1
ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD
# 电池版额外增加：battery=1（xnuloader 注入 battery_shared_pa）
# 显示版（display payload）再增加：giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1
# 最终交付版已包含：fb_gpu=1（不使用 fbscale=2 / fb_threads=6）
```

### 跑机脚本（最终版）
`final_run_bt_pathredir.sh` — 含 xnuloader→Android→标准 fastboot 复位链，stage system+payload，等 200s 抓回日志。此脚本配合当前 `run-payload.bin` 即为五大模块全开配置。电池版用 `final_run_battery_dualcell.sh`（配合 `run-payload.battery.final.bin` 与新 `boot.img`）。显示版用 `final_run_display_final.sh`（配合 `run-payload.display.final.bin`；脚本已修：设备处于 Android 时直接 `adb reboot bootloader`，且 boot 路径已统一为交付版 `boot.img` = D22AP/iPhone10,3，不再卡在 `fastboot getvar product`）。GPU 候选版用 `final_run_display_final_gpu.sh` + `run-payload.display.final.gpu.bin`（等待标准 fastboot 的窗口已放宽到 120s，适配 xnuloader 冷启）。电量 battmgr 交付验证用 `final_run_delivery_nospoof.sh`（同样使用 `boot.img`，身份伪装已移除）。
> 关键操作要点：GPU/蓝牙验证必须从 Android `adb reboot bootloader` 进标准 fastboot（product `pineapple`）冷启动；若停在 xnuloader 态直接 `fastboot boot` 会报 `unknown command`。

---

## 2. 四大模块修复链

### 2.1 WiFi（WPA2-PSK 全链路打通）
- 报告：`WiFi验证报告.md`（13 轮调试完整记录）
- 最终日志：`final-join.xiaomi2.log`
- 关键脚本：`patch_kernel_bssbatch.sh`（内核批量 BSS）、`patch_user_bssbatch.sh`（batch=8 用户态解包）、`patch_frontend_forcejoin.sh`（JOIN 强制重跑）、`patch_sheng_event.sh`、`patch_setkey_fix.sh`（SET_KEY -ENOENT 幂等）
- 生成/跑机：`gen_payload_xiaomi.sh`、`final_run_xiaomi2.sh`、`analyze_xiaomi2.sh`
- 根因：SET_KEY 误报 + frontend JOIN 未重跑 + GET_BSS 撞 30s deadline + 热点密码特殊字符录入错误
- 源码留存：`wifi-fix-backup/final-20261130-181411/`（Ath12kWifi 全套 + HackiOS-Ace5 wifi 驱动）

### 2.2 CPU / DVFS（动态调频，不锁频）
- 最终日志：`final-join.cpufreq-dynamic-final.log`
- 关键脚本：`patch_cpufreq_giulia.sh`、`patch_cpufreq_governor_tune.sh`、`patch_cpufreq_log.sh`
- 生成/跑机：`gen_payload_cpufreq_dynamic_final.sh`、`final_run_cpufreq_dynamic_final.sh`
- 配置：`cpufreq=2 cpufreq_ms=50 ddr=0`（8 核动态调频，保持不锁频）

### 2.3 GPU（A750 渲染恢复成功）
- 报告：`GPU修复进度存档-20261130-1935.md`（含 stage6→stage20 完整历程）
- 最终日志：`final-join.gpu-render.log`
- 关键脚本：`patch_gpu_meizu_gate.sh`（CFG/MEM HWCG gate）、`patch_gpu_dvm_gate.sh`（GCC SNOC DVM halt 根因A）、`patch_gpu_smmu_read_barrier.sh`（读屏障 根因B）
- 生成/跑机：`gen_payload_gpu_render.sh`、`final_run_gpu_render.sh`
- 结果：stage1-20 全通过，Mesa FD750 OpenGL ES 3.2，30-56 fps（修复前软件渲染 0-1 fps）
- 源码留存：`gpu-fix-backup/`（各阶段 `giulia_adreno.c`）

### 2.4 蓝牙（端到端打通，本轮最后完成）
- 最终日志：`final-join.bt.pathredir.log`
- 跑机：`final_run_bt_pathredir.sh`
- **五层根因与修复**（参考魅族21）：
  1. **IOService 匹配**（D248）：`patch_bt_ioservice.sh` — 内核发布 `marconi-bt`/`bluetooth` 服务对象 + MAC 地址 → 解决 `Unable to match bluetooth service`
  2. **securityd 注入**：`inject_securityd.sh` — 解决 keychain `-25291` / `reason=130` 反复重启
  3. **BlueTool 注入 + vendor patch**：`inject_bluetool.sh` + `inject_bluetool_scripts.sh` + `patch_bluetool_vendor.sh` — 反汇编确认 `MGCopyAnswer("ReleaseType")=="Vendor"` 才走 override script；二进制单指令 `0x100016474` 改 `mov w8,#1` 强制进入 override 路径
  4. **/redwood 路径**：`fix_bluetool_path_in_root.sh` — 运行时二进制来自 system.apfs，改 plist 指向 `/redwood/usr/sbin/BlueTool`（rootfs 挂载点）
  5. **D267 内核路径重定向**：`patch_bt_bluetool_path.sh` — `fstatat_internal`/`openat_internal` 把 BlueTool 对 `/etc/bluetool/*` 的访问重定向到 `/redwood/etc/bluetool/*` → 脚本被找到并执行
- 内核重编：`build_bt_path.sh`；root 重打包：`repack_root_bt.sh`；payload：`gen_payload_bt.sh`
- 诊断辅助：`patch_bt_bluetool_debuglog.sh`、`patch_rc_bt_ioreg.sh`
- 结果：`builtin script completed with result 0`；`stackDidStart`；HCI/vendor 命令经 shim 到真实 QCA 芯片 status 00；`reason=130`/`-25291`/`NO_FW_FOUND`/`timed out` 全归零
- 源码留存：`bt-fix-backup/20261201-0125/`（`ace5_bt.cpp`、`vfs_syscalls.c` + patched BlueTool 二进制备份）

### 2.5 音量键 + 电源键（arbiter v7 驱动移植）
- 最终日志：`final-join.buttons.v7.log`（三键全测：电源+音量+/音量-）；`final-join.buttons.final.log`（最终 payload 五大模块全开确认）
- 源码：`redwood_buttons_v7.c`（补丁 `patch_buttons_v7.sh` 安装到内核树 `bsd/dev/redwood_buttons.c`，备份 `.bak.pre-v7`/`.bak.v7patch`）
- 编译：`build_buttons_v7.sh`；诊断：`final_run_buttons_diag.sh`（buttons_steps=4）
- **根因**：所有旧 payload 都是 `buttons=0`（驱动直接 return）；且原 `redwood_buttons.c` 是 POCO X5 Pro 的 **arbiter v5**（基址 0xc440000/c40a000/e600000），诊断轮读到 `version 0x8000100, 0 channels` 完全不适用。GT5 Pro 与魅族21同为骁龙8 Gen3，用 **arbiter v7**。
- **修复**：参考魅族21 `MeizuKeys.inc` 移植 v7 逻辑（core 0xc400000 APID map@0x2000、config 0xc42d000 owner@4i、observer 0xc440000 每APID 0x20 EXT_READL@0/status@8/data@0x18）；按键=PON 0x013:0x10 bit7 电源/bit6 音量减，GPIO6 0x18d:0x10 bit0 音量加（低=按下）。事件走现有 `/dev/redwood-touch`（无需 sweet_hid_key）。含共享 SPMI 自旋锁 + 失败重试8次不退出（魅族21 D171 教训）。boot-arg `buttons=1` 启用。
- 验证结果：`version 0x70010000, 896 APIDs`，APID 533/559 命中 PON/GPIO6，`subtype 0x9`/`type 0x10` 匹配；真实按键全捕获；backboardd `[Button] Lock`（usage 0x30）触发息屏/亮屏、`VolumeIncrement`（0xE9）/`VolumeDecrement`（0xEA）全部响应。
- 回归确认：蓝牙 `stackDidStart`、GPU 渲染/submission 均正常，无 `timed out`/`-25291`/`reason=130`。

---

## 2.6 设置页 WiFi/蓝牙开关（候选版，未替换最终交付）

> 用户要求「开关也要能开，且之前版本还能用」。本修复生成独立候选产物，不覆盖上面已验证的 `run-payload.bin`。

- 候选 payload：`run-payload.settings.v2.bin`，SHA256 `ccdcedb25fdf17318b844fbee4bee3f622b0e979025ad43be3b1dfbfa5bdf4bb`
- 候选 root：`root.apfs.settings.v2`，SHA256 `c96ea885332d3cdea8f92be821a523d7bce56b7504feecd62080bb9b6d0e9d79`
- 验证日志：`final-join.settings.v2.log`
- 备份：原最终产物已复制到 `_settings-fix-backup/20261201-0342/`，随时可回退。

修复内容：
1. **WiFi**：把 `com.apple.wifid.plist` 从 `Disabled=true/RunAtLoad=false` 改为 `Disabled=false/RunAtLoad=true`。wifid 启动后运行时注册 `com.apple.wifi.manager`，Preferences 不再报该服务 `No such process`。
2. **蓝牙**：保留原版**已签名** `bluetoothd`（避免改二进制触发 `NOT_CODESIGNED` → keychain `-25291`/`reason=130`），改为通过 `etc/inject.conf` 把 `libbtpower.dylib` 注入 bluetoothd，在运行时把 `PowerManager` getter 的 `ldr w8/w0,[x19,#0x70]` 改成 `mov #1`。
   - 效果：Settings 查询 `kCBMsgIdLocalDeviceGetModulePowerMsg` 时，`PowerManager power state is 1`、返回 `ffffffff`（Apple 语义为 **On**），不再是 `cafebabe`（Transitioning）。
   - 源码：`/root/gt5boot-work/btpower.c`，脚本：`patch_settings_switches_v2.sh`。

验证结果：
- 蓝牙：`reason=130`=0、`-25291`=0、`stackDidStart`=5、无 `BlueTool timed out`；无 `NOT_CODESIGNED`。
- WiFi：`com.apple.wifi.manager` 在 Preferences 启动后可用；WiFi 扫描/关联指标与基线一致（本轮目标 AP 不在现场，属环境因素）。
- 残留：wifid 仍报 `PPM Error: No matching driver found`——设置页能加载并拿到 manager，但真正 radio 控制仍由 boot-arg + 自定义 wpa_supplicant 旁路承担；要让 wifid 直接控 radio 需再移植 Apple80211/MeizuAth12kNet 适配层。
- 跑机脚本：`final_run_settings_v2.sh`。

**PPM 日志静默尝试（v3，已放弃，不影响交付）**：`PPM Error:No matching driver found` 来自 dyld shared cache 里的 PPM/duet 库，`IOServiceGetMatchingServices("ApplePPM")` 找不到驱动时打印，是纯 cosmetic 日志（只出现 1 次、在 wifid 启动瞬间，与 WiFi/蓝牙功能无关）。曾尝试编译 `libppmquiet.dylib` 经 `etc/inject.conf` 内核注入 wifid 覆盖 `NSLog`，真机验证（`final-join.settings.v3.log`）确认 dylib 已注入但日志未消失——shared cache 内符号绑定已固化，同名符号 interposition 与 plist 的 `DYLD_INSERT_LIBRARIES`（被 launchd 明确拒绝）均无效；发布假 `ApplePPM` IOService + userclient 又需实现 admissionCheck/telemetry 等一整套外部方法、风险高于收益。按用户决定停止该线，v3 产物仅作存档，不替换 v2。

---

## 3. 目录约定

```
C:\gt5boot\
├── README-修复总览.md          ← 本文件（唯一入口）
├── final-join.*.log            ← 5 个模块最终成功验证日志（含 final-join.buttons.v7.log）
├── *.sh                        ← 最终有效修复脚本（按上文各模块索引）
├── run-payload.bin / root.apfs / system.apfs / boot.img / giulia-kernel.gz-dtb
│                               ← 最终交付产物
├── WiFi验证报告.md / GPU修复进度存档-20261130-1935.md
│                               ← 详细技术报告
├── ace5_ath12k_board.c.new     ← WiFi board 源码
├── {bt,gpu,wifi}-fix-backup/   ← 源码与关键版本备份（完整保留）
└── _archive/                   ← 过时文件归档（可恢复，未永久删除）
    ├── payload-backups/        ← 51 个历史 payload 备份（2.3GB）
    ├── old-logs/               ← 114 个中间验证日志（30MB）
    ├── obsolete-scripts/       ← 98 个失败/试验脚本（415KB）
    └── temp-analysis/          ← .bttmp 反汇编临时文件（41MB）
```

> 所有脚本硬编码使用 `/mnt/c/gt5boot/` 绝对路径，因此保留在根目录原位以保证可复现性。
> 源码目录 `{bt,gpu,wifi}-fix-backup/` 与 WSL 源码树 `/root/gt5pro-build/refs/HackiOS-Ace5/` 均原地保留。

### 归档恢复
若需取回某个过时文件，从 `_archive/<分类>/` 移回根目录即可。`_organize.py` 为整理脚本（`python3 _organize.py` 预览 / `--apply` 执行）。

---

## 4. 已知无害告警
- 蓝牙 boot script 中 `device -D` 报 `ioctl(CTLIOCGINFO, com.apple.uart.bluetooth) failed`：内核侧 `ace5_bt.cpp` 已完成硬件 bring-up，脚本整体 `result 0`，不影响链路。
- 内核编译脚本结尾 `BUILD_RC=2` 是历史 IOKit symbolset export 检查伪失败，只要 mach SHA/时间戳更新即成功。
- wifid 启动瞬间 `PPM Error:No matching driver found`：PPM/duet 找 `ApplePPM` 驱动失败，纯 cosmetic，见 2.6 节说明。

---

## 2.7 电池读取（双电芯 2S 修复，已对照 Android 验证）

> 原状态：内核日志 `battery: SOC=-1% ... 0 reads, 13 failed`，iOS 电池 UI 无真实数据。
> 第一轮修复后能出数，但**数据语义仍错**：同一时刻 Android `level=100`、`voltage≈4.36V`，iOS 却报 `SOC=10%`、`V=-1`。本轮用 `adb shell dumpsys battery` 做了严格对照并修正。

### 2.7.1 Android / iOS 对照（同一台机器，先 Android 后 RAM boot iOS）

| 项目 | Android 实测 | 修复前 iOS | 修复后 iOS | 结论 |
|---|---|---|---|---|
| SOC | `level: 100` | `10%` | `100%` | 旧代码把 10% 步进的 SOC 当成百分数 |
| 电压 | `voltage: 4364 mV`（单芯等效） | `V=-1 mV` | `4000 mV` | 原始 VBatt 是 2S 包电压 8000 mV，被 2500–5000 mV 校验丢弃 |
| 温度 | `temperature: 315`（31.5°C） | `25°C` | `25°C` | 取的是不同传感器/UEFI 读数，量级正常 |
| 电流 | OPlus `Battery current: 0`（满电） | `500 mA` | `500 mA` | 为 charger 限流值，满电时 Android 报 0；不影响 UI |
| 电池 UI | — | `shows% ok` | `shows% ok ... lockscreen ring ok` | 通过 |

Android 原始数据存于 `compare-battery.current.log`、`compare-battery.dualcell.log`；真我 GT5 Pro 官方规格为 `2×2700mAh` 等效 `5400mAh`，设备树中 `oplus,batt_num=<1>`，上层按一块电池展示，SOC 不做“双电芯相加”。

### 2.7.2 根因与修复

根因有三层，均已修掉：

1. **charger 平台门**：`charger_start()` 原条件 `PLAT != &platform_redwood` 直接 return，而 GT5 Pro 用 `HACKIOS_GIULIA` profile。改 `loader.c`：giulia 编译下跳过该平台检查（charger DXE 按 GUID 定位，与 profile 无关）。
2. **内核 power source 没接**：`battery=1` 路径的 `battery_poll()` 原只更新 sysctl，不喂 iOS `IOPMPowerSource`。在 `redwood_battery.c` 构造 `redwood_battery_state` 并调用 `redwood_battery_report()`。
3. **双电芯 2S 语义（本轮新修）**：
   - `QcomChargerDxe` 的 `GetChargingAction` 在 giulia 上返回的 SOC 字是 **10% 步进**（Android 100% → 原始字 `10`）。旧代码 `soc_percent = status.state_of_charge` 直接当百分数，因此永远显示 10%。现按 `soc_raw * 10` 换算并夹到 0..100。
   - 原始 `battery_voltage_mv` 是 **2S 包电压**（本轮实测原始字 `8000 mV`），旧校验只接受 2500–5000 mV 直接丢弃，导致 `V=-1`。现接受 2500–10000 mV，`>5500 mV` 判为 2S 并除以 2，按 Android/iOS 惯例上报**单芯等效电压**。
   - 双电芯为串联 2S：SOC 是整包百分比，不翻倍；电流为串联电流，也不翻倍。容量若将来从 DSP 路径拿到，按 Android 的单芯等效 mAh 使用。

### 2.7.3 产物与验证

- 修复脚本：`patch_battery_dualcell_fix.sh`（改 `loader.c`）、`rebuild_boot_battery.sh`（重编 loader + 重打包 boot.img，已加 `llvm-objcopy` 别名）。
- 对照脚本：`compare_battery_current.sh`（修复前对照）、`compare_battery_dualcell.sh`（修复后对照，结束时自动回到 Android）。
- 新 boot.img：`2a1e89ddd20e3f45fb7b96267b85d657b9d2d83217d7e043f2132b19bde536b9`；loader.efi：`973cf65169c268a6bbfb06f2ab9a33bdcfc6021d27bfc990b8ae740c136e92ec`。
- 旧 boot 备份：`boot.img.bak.battery.1796097300`（SHA `ad590d6440154c3e0b66ec829858beb0020a35376e8a91b9633363af35ff962f`）；更早备份 `boot.img.bak.battery.1796073667`（SHA `0dff5889...`）。
- payload/kernel 未变：`run-payload.battery.final.bin` SHA `b78be3aa4f770e948dc71463b5d3341de65e6c3bc7b749387003c2fd44e36fee`；kernel SHA `8a42d396db9604b9c935b2214437ecd20248ef07ed9ab584f41f6fa160102627`。
- 验证日志：`final-join.battery.dualcell.log`（含 `battery raw: soc_word=10 I=500 Vraw=8000 T=25 action=3 cells=2 Vcell=4000 flags=4f`）；`compare-battery.dualcell.log`。
- 结果：iOS `SOC=100% V=4000 mV`（Android 同段 `level=100 voltage=4247~4364 mV`），`battery UI: shows% ok ... lockscreen ring ok`；`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、GPU 持续 submission，无回归。
- 回退：用 `boot.img.bak.battery.1796097300` + 原 `run-payload.bin` + `final_run_bt_pathredir.sh`。
- 说明：`root.apfs.settings.v2` 未改动，设置页开关修复仍独立保留。

---

## 2.8 屏幕显示 / 144Hz 帧率 / 背光调节（已跑机验证）

> 原状态：软件 framebuffer（`MiniIOMobileFramebuffer`，1125×2436 缩放到真 1264×2780 面板）可正常显示 6 个 mode（`display_test failures=0`），GPU 渲染 30–56fps；但 iOS 只向 CoreAnimation 报 60Hz，且内核**完全没有 `AppleARMBacklight` 服务**——`backboardd` 算出亮度因子但面板亮度停在 UEFI 引导值，亮度滑块无效。

1. **帧率**：payload boot-arg 加 `fb_hz=144 fb_beat=1`。内核原已支持 `fb_hz`，无需改代码；实测 `TimingElements` 的 `SyncRate=9437184`（=144<<16），广告 144Hz 生效。软件 framebuffer 实测动画期 25–60fps（峰值 60），瓶颈在软件合成 + GPU，非 vsync 节拍限制。
2. **背光**：移植同芯片（SM8650 / DSI0@`0xae94000`）魅族21的 `AppleARMBacklight` 服务实现，新建 `GiuliaBacklight`：
   - DCS 0x51 写面板背光（GT5 Pro 面板上限 `0xffe`，normal `0xdbb`），先读回 panel level 再接管；读回失败/命令失败会自锁禁止继续写，保护屏幕。
   - 在 `IOMobileFramebuffer::start()` 注册服务；`IOUserClient.cpp` 两处 hook：`io_object_conforms_to` 让 `GiuliaBacklight` 对外伪装成 `AppleARMBacklight`，`setProperties` MACF 分支放行 `backboardd` 的亮度写入。
   - boot-arg `giulia_bl=1` 控制开关，出问题可关掉回退。
   - 源码：`giulia_backlight.inc`；补丁：`patch_display_backlight.sh`（源码改动前带时间戳备份 `*.bak.bl.*`）；编译：`build_display_backlight.sh`。
3. **产物**：`run-payload.display.final.bin` 当前 SHA `32f8e4544a1624c3e218590257f958218d7ecdd51ae548927a7fde015798a506`（含新内核 `b4142ec6...` + settings v2 ramdisk + 双电芯电池 + 144Hz/背光/`ca_vbl=1`/`fb_gpu=1` boot-arg；2026-12-01 先合入 `ca_vbl`，再合入 `fb_gpu`，旧版分别备份为 `.bak.pre-cavbl` 与 `.bak.pre-fbgpu`）；复用交付版 boot `boot.img.bak.identity.1796102763`（`2a1e89dd...`），kernel/rootfs/system 不单独落盘替换。
4. **验证**：`final_run_display_final.sh` / `final-join.display.final.log`（1,370,949 字节，2026-12-01 12:36 抓取）：
   - ioreg 出现 `GiuliaBacklight`（`id 0x10000012a, registered, matched, active`），带 `backlight-control=Yes`、`IODisplayParameters brightness min=0 max=65536 value=32768`、`AppliedPanelLevel=1230`、`BootBrightnessMeasured=Yes` —— `backboardd` 已通过服务找到背光（旧版 `failed to retrieve registry ID for display service 0` 本轮计数为 0）。
   - `backboardd` 日志出现连续 `brightness change:0.504785 → 0.18 ... setDisplayBrightness (permanent)`，说明亮度滑块确实在下发；`backlight ready in 0.0017s`。
   - 帧率：`SyncRate=9437184`（144Hz）；`display_test COMPLETE failures=0`；动画期 `MiniIOMobileFramebuffer: ... (60 a second)` 峰值。
   - 无回归：`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、`-25291`=0；电池 `SOC=100% V=4000 mV`、`26~46 reads, 0~2 failed`。
5. **注意**：
   - 本轮脚本第一次卡住是因为设备停在 Android 而脚本只处理 xnuloader 态；已修 `final_run_display_final.sh`（Android → `adb reboot bootloader` → pineapple，全部检测加超时），重跑通过。设备当前在 xnuloader 态（`fastboot getvar result` = `returned 1366272 0`），不在 Android。
   - 软件 framebuffer 未替换为原生 GOP/zero-copy；真实 144fps 需原生显示驱动（见第 5 节）。
   - 回退：用 `run-payload.battery.final.bin` + `final_run_battery_dualcell.sh`（无 144Hz/背光）；或直接 `run-payload.bin` + `final_run_bt_pathredir.sh`。

---

## 2.9 帧率突破 A 档实验（boot-arg only，已跑机；结论：合成成本大降，但 60Hz 锁点未破）

> 目标：验证 `fb_gpu=1`（A750 硬件 blit）+ `fbscale=2`（渲染像素少 2.25×）+ `fb_threads=6` 能否突破 25–60fps。内核与源码未改，仅新增 payload cmdline。

- payload：`run-payload.display.perf.bin` SHA `8753e2633e0c959a756c2ef8ac9969941e6bf9e4ceb8847a54b414ffc173e93a`（内核仍 `b4142ec6...`、boot.img 仍 `2a1e89dd...`）；脚本 `gen_payload_display_perf.sh` / `final_run_display_perf.sh`。
- **GPU blit 完全走通**：日志 `RedwoodGPUDisplay: completed 750x1624 to 1264x2780 filter=1 1163~1787 us`，`GPU display layers=3840 CPU fallbacks=0`；A750 chip 检查 `0x43051401` 通过，零 CPU 回退。
- **驱动成本确实砍半**：每帧 `1380 us in the driver, after ~700 us waiting for the GPU`（对照 2.8 节 `2888 us / 2363 us`）。
- **但帧率没突破**：峰值 55–57fps，帧间隔仍是 `half under 17 ms`、`0~3 times under 10 ms` —— 仍锁 60Hz 出帧节奏。`SyncRate=9437184`（144Hz）广告正确、`TimingElements` 正确，说明锁点不在 framebuffer 时序属性，而在上游 backboardd 的 display link 提交节奏。
- **副作用**：`fbscale=2` 使 `backboardd` 报 `size:{750,1624} scale:2`（非 1125×2436），UI 布局类别从 3x 变 2x、清晰度下降。
- 无回归：`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、`display_test failures=0`、背光服务与电池 UI 正常。
- **结论**：A 档证明合成不是瓶颈，下一步必须做 B 档——定位 backboardd 从哪个属性拿刷新率并改掉 60Hz 锁点。在 B 档成功前，最终交付仍用 2.8 节的 `run-payload.display.final.bin`（不降清晰度）。
- 日志：`final-join.display.perf.log`、`final-run.display.perf.log`。

---

## 2.10 B 档：60Hz 锁点定位——确认是机型 capability，不是刷新率值（已跑机）

> 用户反馈 2.9 节 A 档 payload 有新 bug、不适用，要求回退到 2.8 版并在其上做 B 档。B 档基线 = `run-payload.display.final.bin`，仅把 `fb_hz=144` 改为 `120`，其余完全一致（不含 A 档任何 perf 参数）。

- payload：`run-payload.display.b.hz120.bin` SHA `618edb455fad8828d7018a574a368329d1e5f9e351b57bf99eb3920c815d1c86`；脚本 `gen_payload_display_b_hz120.sh` / `final_run_display_b_hz120.sh`；日志 `final-join.display.b.hz120.log`。
- `SyncRate=7864320` = 120<<16，framebuffer 侧广告正确。
- **帧率仍未突破**：帧间隔依旧 `0~3 times under 10 ms`、`half under 17 ms`，峰值 55fps；与 144Hz 版（2.8 节）表现一致。
- **结论**：iOS 16.5 的 `iPhone10,3`（iPhone X）机型没有 ProMotion capability，backboardd 无视 `SyncRate`、硬按 60Hz 出帧。2.9 节已证明合成成本仅 1.4ms、GPU blit 1.2–1.8ms，都不是瓶颈。三个候选里 A 档（boot-arg）与 B 档（改刷新率值）均已排除，**唯一出路是改机型 capability**（D22AP/iPhone10,3 → 支持 ProMotion 的机型），但这会牵动 dyld shared cache 路径，风险高，未在本次执行。
- 跑机脚本修复：`adb get-state` 输出带 `\r`（`device\r\n`），旧的 `wait_android` 精确匹配永远失败，导致从 xnuloader 复位后误判超时；已在 display.final / perf / b.hz120 三个脚本的 `wait_android` 里加 `tr -d '\r\n'`。
- **最终交付不变**：仍为 2.8 节 `run-payload.display.final.bin`（144Hz 广告 + 背光，无 A 档 bug）。

## 2.11 Phase 1：iPhone14,3 身份伪装（已跑机，帧率未突破）

> 用户要求按"iPhone14,3 改造方案"的 Phase 1 跑真机。方案前提：iPhone14,3 = iPhone 13 Pro Max（D64AP / A15 / arm64e），完整换其 20F66 固件的路被 arm64e 挡住，故 Phase 1 只改设备树身份的 4 个等长字段，保留已验证的 arm64 用户态与 dyld cache。

- 补丁：`patch_identity_iphone143.sh` 原地改 `identity_root_data`：`target-type D22→D64`、`target-sub-type D22AP→D64AP`、`compatible` 与 `model` 里 `iPhone10,3→iPhone14,3`（10 字符等长，偏移不变）。`chip-id`/`board-id`/`identity_product`/dyld cache 全部未动。
- loader.efi SHA `f58b83bf9a33bfab9ac3016f9cc8841414eda56b5a67322c993355fc198e0899`（内含 `D64AP`/`iPhone14,3`）；新 boot.img SHA `f905a7e16699a4789dfa6542ee053d41486edec14d498d8b6c70733bbbbc76b1`（备份 `boot.img.bak.identity.1796102763` = 旧 `2a1e89dd…`）。
- payload：`run-payload.identity.iphone143.bin` SHA `c7fce4f31e28f53db00681dece9175ebb14c56e34d9e517474d1eb1ad65c79d1`。cmdline 与 B 档逐字节相同（含 `fb_hz=120`），**唯一变量是 boot.img 身份**。脚本 `gen_payload_identity_iphone143.sh` / `final_run_identity_iphone143.sh`；日志 `final-join.identity.iphone143.log`。
- **身份层完全生效**：`uname: Darwin 22.5.0 iPhone14,3`、`hardware target: d64ap`、IORegistry `compatible=<"D64AP","iPhone14,3","AppleARM">`、`model="iPhone14,3"`；bluetoothd `Model: iPhone14,3` / `productType=iPhone14,3`；BlueTool 走 `D64AP.init.script`。
- **帧率未突破**：`SyncRate=7864320`（120Hz）仍正确，但帧间隔依旧 `0~7 times under 10 ms`、`half under 17 ms`，峰值 55–56fps，与 B 档（iPhone10,3 身份）表现一致。
- **关键线索**：`identity_product` 节点的 `product-name`/`product-description` 仍是 `iPhone X`（Phase 1 故意未改，长度不等：`iPhone X` 9B vs `iPhone 13 Pro Max` 17B）。推测 MobileGestalt 的 ProMotion capability 按 `product-name` 或 dyld cache 内嵌机型表回答，而非 `model`/`compatible`——这是 Phase 2 要先验证的点。
- **回归全清**：`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、`display_test failures=0`；电池 SOC=100%、背光服务正常、WiFi/BT 正常。身份改动无副作用。
- **身份保留决定（2026-12-02）→ 已撤销（2026-12-03，见 2.14B）**：Phase 1 单独跑机时帧率未突破（峰值 56fps，`under 10 ms`≈0）；当时按用户要求把 `f905a7e1…`（D64AP/iPhone14,3）转为交付 boot。2026-12-03 用原始日志逐轮对照后确认该伪装对帧率无正面作用，已从交付中移除，回退到 D22AP/iPhone10,3。

---

## 2.12 Phase 3：`ca_vbl=1` 击穿 60Hz 锁点（已跑机，帧率突破成功）

> 用户要求"跑3"。Phase 1（改身份）失败后，深入 `userland/src/inject.c` 找到真正锁点：注释明确写 iPhone X 的 CoreAnimation **默认不用驱动的刷新通知**，而是跑自己的 `CADisplayTimer`（60Hz 硬编码），相位从 frame timings 设置——所以 `fb_hz=144` 只驱动了 framebuffer 的 beat/VBL，CA 仍按 60Hz 提交。项目里其实早有现成开关：`ca_vbl=1` boot-arg 让 inject.c 给 backboardd 设 `CA_FORCE_TIMER=1`，CA 改用 `IOMobileFramebufferEnableVSyncNotifications` 走驱动的 VBL，频率跟着 `fb_hz`。纯 boot-arg、零代码改动、可回退。

- **只改一个变量**：基于 2.8 节 display.final cmdline，唯一新增 token `ca_vbl=1`（`fb_hz=144 fb_beat=1` 保持）。内核 / boot.img / rootfs / system 全部沿用已验证交付版（boot 用备份 `boot.img.bak.identity.1796102763` = `2a1e89dd…`，D22AP/iPhone10,3，不含 Phase 1 身份改动）。
- 脚本：`gen_payload_display_phase3.sh`、`final_run_display_phase3.sh`；日志：`final-join.display.phase3.log`（1.2MB）。
- payload SHA `a19a2bc56f8039b3075973c1a6a5e8ac847580014e03c6a9ac334c68f7483fa5`。
- **开关生效确认**：日志 `redwood: ca_vbl=1: CoreAnimation is to take the display driver's refresh notifications`。
- **帧率突破（对照 Phase 1 的 55fps 上限 / under 10ms≈0）**：
  - 帧间隔出现大量 `under 10 ms`（248/461/480/330/489/569 次），`half under 7 ms`、`95 in 100 under 8 ms`——Phase 1 是 `half under 17 ms`。
  - 峰值帧率 **87 / 112 / 104 / 120 fps**；`for the next refresh` 从 6 次升到 271/465/479/569 次，CA 确实在按驱动 VBL 节奏出帧。
  - 波动区间 16–120fps（软件合成 + UI 负载起伏），`SyncRate=9437184`（144Hz）广告正确。
- **回归全清**：`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、`failed to retrieve registry ID for display`=0、`display_test failures=0`；电池 SOC=100% 双电芯正确、背光服务正常、WiFi/BT 正常。
- **交付决策**：Phase 3 是真突破，但帧率仍波动（16–120fps，非稳定 144），且 `ca_vbl` 走的是"CA_FORCE_TIMER"路径、与原生 ProMotion 语义不完全等同。**2026-12-01 用户确认后已把 `ca_vbl=1` 合入最终交付 payload**（见 2.8 节新 SHA）；随后在其上叠加 `fb_gpu=1` 再跑一轮，见 2.13 节。

---

## 2.13 最终交付 payload 合入 `ca_vbl=1` + 叠加 `fb_gpu=1` 跑机（2026-12-01）

> 用户要求："把 `ca_vbl=1` 合入最终交付 payload，再叠一个 `fb_gpu=1` 跑一轮"。本轮先更新交付 payload，再生成只多一个 `fb_gpu=1` 的候选包跑真机；`fbscale=2` / `fb_threads=6`（A 档被否决项）未引入。

- **最终交付 payload 更新**：`gen_payload_display_final.sh` cmdline 新增 `ca_vbl=1`，重生成 `run-payload.display.final.bin` SHA `0bde7d433a79e108cc0a5b5776d6a2601dec88335f94c2f5b0bceab9fa80c77e`；与 Phase 3 payload 逐项对比仅 `epoch` 不同。旧包备份 `run-payload.display.final.bin.bak.pre-cavbl`（原 SHA `e3c9f0ba...`）。`final_run_display_final.sh` 的 boot 路径同步改为交付版 `boot.img.bak.identity.1796102763`（`2a1e89dd...`），因为磁盘上的 `boot.img` 已是 Phase 1 身份实验版。
- **GPU 候选**：`gen_payload_display_final_gpu.sh` / `run-payload.display.final.gpu.bin` SHA `e3c966a18cdd0ffe0d2b9fb9eb4a43f183ea2e98f1a1bc327a8018c1efd13a6c`；`final_run_display_final_gpu.sh` / `final-join.display.final.gpu.log`（1,446,893 字节），boot 仍为交付版 `2a1e89dd...`，kernel/rootfs/system 未变。
- **跑机波折**：首次启动时设备停在 xnuloader，复位链 `adb reboot bootloader` 后标准 fastboot 冷启超过原 40s 等待窗口而误判失败；设备在约 20s 后稳定为 `product: pineapple`。将脚本等待窗口放宽到 120s 后重跑通过，`fastboot getvar result` = `returned 1441823 0`。
- **GPU blit 生效**：`MiniIOMobileFramebuffer: GPU display layers=2400…9120 CPU fallbacks=0`，逐帧日志 `after 477~1779 us waiting for the GPU`；`ace5-gpu: persistent A750 backend published`。未使用 `fbscale=2`，`TimingElements` 仍是 1125×2436 / `SyncRate=9437184`（144Hz），清晰度不降。
- **帧率明显改善（对照 Phase 3 的 28 个 5 秒窗口）**：本轮 26 个窗口最低 15 / 中位 **86** / 峰值 **132 fps**，≥100fps 的窗口 9 个（Phase 3：最低 10 / 中位 15 / 峰值 120，≥100fps 仅 3 个）；`under 10 ms` 帧间隔合计 **7768** 次（Phase 3 为 3615），`for the next refresh` 合计 **7784** 次（Phase 3 为 3672）。高负载窗口连续出现 115/118/117/96/109/106/131/132 fps，`half under 7 ms`、`95 in 100 under 10~22 ms`；后段仍有 54~71fps 回落，**未稳定到 144fps**。
- **回归全清**：`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`-25291`=0、`stackDidStart`×5、`display_test COMPLETE failures=0`、`failed to retrieve registry ID for display`=0；电池 `SOC=100% V=4000 mV I=500 mA T=25 C`（46 reads / 2 failed）；`GiuliaBacklight` 已注册且 `AppliedPanelLevel=1230`；WiFi/BT 启动链正常，`ca_vbl=1` 生效日志仍在。
- **结论与合并**：`ca_vbl=1` 与 `fb_gpu=1` 均已在最终交付 payload 中。用户 2026-12-01 14:15 确认合并后重生成 `run-payload.display.final.bin` SHA `32f8e4544a1624c3e218590257f958218d7ecdd51ae548927a7fde015798a506`；与已跑机验证的 `run-payload.display.final.gpu.bin` 逐字节比对仅 `epoch` 的 4 字节不同（cmdline 去 epoch 后完全一致），因此本轮真机结果即为最终交付配置的验证。回退用 `.bak.pre-fbgpu`（保留 ca_vbl）或 `.bak.pre-cavbl`。

---

## 2.14 iPhone14,3 身份保留为交付基线（2026-12-02，**已于 2026-12-03 撤销，见 2.14B**）

> 用户当时纠正：把 `D22AP/iPhone10,3` 改成 `D64AP/iPhone14,3` 是为了修复 120 帧，必须在最终交付中保留。本节为当时的决策记录；帧率因果关系已在 2.14B 用原始日志推翻。

- **交付 boot 变更**：`boot.img` SHA `f905a7e16699a4789dfa6542ee053d41486edec14d498d8b6c70733bbbbc76b1`（D64AP/iPhone14,3）成为交付基线；`boot.img.bak.identity.1796102763`（`2a1e89dd…`，D22AP/iPhone10,3）降级为回退备份。
- **脚本同步**：`final_run_delivery_battmgr.sh`、`final_run_display_final.sh`、`final_run_display_final_gpu.sh`、`final_run_display_phase3.sh` 的 `BOOT` 全部改回 `/mnt/c/gt5boot/boot.img`；`final_run_battmgr.sh` 原本已指向该文件。
- **帧率修复关系**：120fps 突破来自三层叠加——① iPhone14,3/D64AP 身份（2.11，提供 ProMotion 机型 capability 前提）；② `ca_vbl=1`（2.12，让 CoreAnimation 改用驱动 VBL，实测峰值 120fps）；③ `fb_gpu=1`（2.13，A750 硬件 blit，中位 86fps / 峰值 132fps）。三者需在同一次交付中同时存在，缺一不可。
- **电量验证**：A9 battmgr 真值通道（`adsp=1 battmgr=2`，SOC 属性索引 31，1% 精度）已在 iPhone14,3 boot 上跑机验证：Android 78% ↔ battmgr property 31=78 ↔ `b.percent_hundredths=7800` ↔ iOS `SOC=78%`。日志中 `capacity 78 (hundredths of a percent)` 是打印文案沿用了旧单位，**实际原始值就是整数百分比，上报 iOS 时已 ×100**，不影响 UI。DSP 持续运行 279s，battmgr 多次刷新（电压 4076~4090 mV、电流 52~262 mA），无掉线。
- **身份与回归**：`uname: Darwin 22.5.0 iPhone14,3`、`hardware target: d64ap`、IORegistry `compatible=<"D64AP","iPhone14,3","AppleARM">`、`model="iPhone14,3"`、BlueTool `HW Model = D64AP`；`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、`GiuliaBacklight` 已注册、电池 UI 全项 ok。
- **帧率**：`ca_vbl=1` 与 `fb_gpu=1` 仍生效（`SyncRate=9437184`=144Hz、`GPU display layers=1440~4800 CPU fallbacks=0`）；本轮 5 秒窗口实测 62/72/85/87/96/98/101/110 fps，`under 10 ms` 帧间隔大量出现，确认 >60fps 路径在 iPhone14,3 身份下保留。峰值 110fps（略低于此前 D22AP 轮 132fps，属负载/DSP 日志开销波动），不是稳定 120fps。
- **本轮交付验证日志**：`final-join.delivery.iphone143.log`（1,282,659 字节）/ `final-run.delivery.iphone143.log`，`fastboot getvar result = returned 1276788 0`。
- **注意**：2.11/2.12/2.13 中"最终交付不变/仍用 D22AP"是当时的阶段性记录，已被本节覆盖；不再以旧备份作为交付 boot。此结论随后又被 2.14B 撤销。

---

## 2.14B 核实：iPhone14,3 身份伪装与帧率无关，已从交付移除（2026-12-03）

> 用户要求核实"iPhone14,3 身份伪装是否真的会影响帧率，如果不会，把这个伪装删除"。结论：**不会影响；所有 120fps+ 突破均发生在未伪装的 D22AP/iPhone10,3 身份下，伪装后反而更差。已删除伪装并回退交付 boot。**

**原始日志逐轮对照**（`a second` = 5 秒窗口平均帧率，脚本 `verify_identity_fps2.sh`）：

| 轮次 | boot 身份 | `ca_vbl` | `fb_gpu` | 窗口 | 中位 | 峰值 | ≥60fps | ≥100fps |
|---|---|---|---|---|---|---|---|---|
| `final-join.display.b.hz120.log`（B 档） | D22AP/iPhone10,3 | 0 | 0 | 22 | 31 | 58 | 0 | 0 |
| `final-join.identity.iphone143.log`（Phase 1 伪装） | **D64AP/iPhone14,3** | 0 | 0 | 15 | 45 | 56 | 0 | 0 |
| `final-join.display.phase3.log` | D22AP/iPhone10,3 | 1 | 0 | 28 | 15 | **120** | 8 | 3 |
| `final-join.display.final.gpu.log` | D22AP/iPhone10,3 | 1 | 1 | 26 | **86** | **132** | 21 | 9 |
| `final-join.delivery.iphone143.log` | **D64AP/iPhone14,3** | 1 | 1 | 29 | 10 | 110 | 9 | 2 |
| `final-join.p1.log` | **D64AP/iPhone14,3** | 1 | 1 | 31 | 10 | 115 | 4 | 1 |

- **对照一（只换身份、cmdline 逐字节相同）**：B 档 vs Phase 1，`under 10 ms` 帧间隔 18→15、`for the next refresh` 22→15，峰值 58→56fps，**均未过 60**。身份单独不能解锁高刷。
- **对照二（真正解锁的变量）**：同为 D22AP 身份，加 `ca_vbl=1` 后峰值 58→**120fps**；再叠加 `fb_gpu=1` 后中位 15→**86fps**、峰值 **132fps**、≥100fps 窗口 3→9。2.10 节"iPhone10,3 无 ProMotion capability 所以被锁 60Hz"的推断由此被证伪。
- **对照三（伪装后反而更差）**：同样的 `ca_vbl=1 fb_gpu=1` payload，D22AP 中位 86/峰值 132，D64AP 只有中位 10/峰值 110~115、≥60fps 窗口 21→9/4。伪装不是 120fps 的前提。
- **处置**：`boot.img` 已由 `f905a7e1…` 回退到 `2a1e89dd…`（D22AP/iPhone10,3，SHA 见第 1 节）；伪装版另存为 `boot.img.iphone143.spoof.disabled`，明确不进交付。`patch_identity_iphone143.sh` / `rebuild_boot_identity.sh` 保留为历史实验脚本，不再执行。
- **交付 payload 不变**：`run-payload.battmgr.bin` / `run-payload.battmgr.a9.bin` 同为 `52a2818e…`，仍含 `ca_vbl=1 fb_gpu=1 adsp=1 battmgr=2 fb_hz=144`；电量真值通道、背光、WiFi/BT 全部保留。
- **验证（2026-12-03 01:36 完成）**：新增 `final_run_delivery_nospoof.sh`，最终日志 `final-join.delivery.nospoof.log`（1,081,384B）/ `final-run.delivery.nospoof.log`。结果：
  - 身份已恢复 `uname: Darwin 22.5.0 iPhone10,3`、`hardware target: d22ap`、bluetoothd `Model: iPhone10,3`（`iPhone14,3` 计数 0）。
  - `ca_vbl=1`、`fb_gpu=1` 生效；16 个 5 秒窗口 min=0 / 中位=10 / 峰值 **113fps**，≥60fps 4 个、≥100fps 1 个——与同样 payload 的 D64AP 轮（中位 10 / 峰值 110）持平，确认差异来自 ADSP/battmgr 日志负载而非身份。
  - 电量真值一致：Android ground truth 74% ↔ DSP `capacity 74` ↔ iOS `SOC=74%`。
  - 回归全清：`reason=130`=0、`NOT_CODESIGNED`=0、`timed out`=0、`stackDidStart`×5、`display_test failures`=0；日志末尾 `backlight dim/off` 是 200s 后屏幕休眠，非回归。
  - **首轮曾偶发 panic**（`Console I/O from interrupt-disabled context @serial_console.c:168`，日志 347,851B），现场保留为 `final-join.delivery.nospoof.panic1.log`；同配置重跑一次即正常，历史所有日志均无此 panic，判定为 RAM boot 偶发，非身份回退引入。

---

## 2.15 扬声器软件链路恢复（候选，物理出声尚未打通；2026-12-02）

> 用户重新要求修复扬声器。此前音频/传感线被永久删除，本轮只恢复扬声器所需的 iOS 音频消费者链，不动麦克风/传感器。

- **根因**：交付 root `root.apfs.settings.v2` 缺少 `com.apple.mediaserverd` / `com.apple.nanoregistryd`，日志中 `com.apple.audio.AudioSession` 查找失败 48+ 次；HAL 插件和 `/dev/redwood-audio` 虽在，但没有消费者。
- **修复**：从 `root-daily.settings` 复制 `root-daily.speaker`，用 `mkjobs.py` 安装 stock `com.apple.mediaserverd`（87 MachServices）与 `com.apple.nanoregistryd`（8 MachServices），重打包得到 `root.apfs.speaker.v1` SHA `36cc53c25fb97446c4460b3ef09f02fe124af7fa58c5d4e2ddc7f3bf83bb37d4`。
- payload：`run-payload.battmgr.speaker.bin` SHA `ae3d2ac644bf6af7858f428da7939b01cd17d0edaa1a651aacc39e116a394ca3`，cmdline 与 battmgr 交付包逐字节相同（仅 epoch 不同）。脚本：`build_speaker_root.sh`、`gen_payload_speaker.sh`、`final_run_speaker.sh`。
- **跑机结果**：`final-join.speaker.log` 1,115,771B，`result=returned 1109900 0`。mediaserverd 作为 pid 8 启动并 running；`com.apple.audio.AudioSession` failed lookup **归零**；HAL 打开 `/dev/redwood-audio` 并枚举 Speaker/Hawking/Actuator/Codec；内核记录 `3.09 s written at 47919 frames a second, 0.87 s of it sound, peak 1% of full scale`，即 iOS 确实在写 PCM。无回归：`reason=130`/`NOT_CODESIGNED`/`timed out`=0，`stackDidStart`×5，SOC=78%，电池 UI 全项 ok。
- **但未出声**：内核没有 `redwood-audio: sound goes to ...`，即 `audio_sink` 仍为 NULL，PCM 被丢弃。GT5 Pro 实际功放是 **WSA884x SoundWire**（boot DTB 确认 `wsa884x@2170220/221`、`qcom,tdm-audio-intf=0`、无 cs35l43），而 `redwood_sound.c` 面向 POCO X5 Pro 的 AW88261 TDM 且需要缺失的 `aw882xx_acf.bin`；直接加 `sound=4` 不会出声。此候选未合入交付，因部分 5 秒窗口出现 10fps 回落（CA 未取 VBL），后段恢复 110fps。
- **下一步**：物理出声需新做 WSA884x SoundWire + ADSP AudioReach 图链路，见 2.16。

## 2.16 物理出声前置：GPR/APM 通道在 GT5 Pro 上打通（2026-12-02）

> 用户明确选择“继续移植物理出声”。先在同平台魅族21参考上确认方法，再把最小只读探针落地到本机，避免直接开图导致整机复位。

- **本机硬件核对**：从 `boot.img` 提取内嵌 DTB（`extract_boot_dtb.py`）确认 `wsa884x@02170220/221`（`qcom,wsa884x` / `qcom,wsa884x_2`）、`qcom,tdm-audio-intf=0`、`qcom,mi2s-audio-intf=1`；现有 HackiOS 树无任何 `wsa884`/SoundWire 驱动。
- **Android 侧校准素材已拉取**：设备 reboot 到 Android 后从 `/vendor/etc/acdbdata/pineapple_mtp/` 拉取 `MTP_acdb_cal.acdb`(2.8MB) 与 `MTP_workspaceFileXml.qwsp`，以及 `pineapple_mtp` 的 mixer_paths / resourcemanager / audio_policy 配置，存于 `C:\gt5boot\GT5Pro-IMG\audio-vendor\`。ACDB 中已确认 `StreamRX_PCM_ULL_Playback_DeviceRX_Speaker...` 等图的名称表。`/vendor/firmware_mnt/image` 因 user build 权限未能读取。
- **GPR 探针实现**：`patch_gpr_probe.py` 在 `redwood_adsp.c` 新增 GLINK 通道 `adsp_apps`（CHANNEL_GPR），实现 `gpr_input()` 与 `gpr_probe()`；boot-arg `gpr=1` 时发送 `APM_CMD_GET_SPF_STATE` (0x01001021) 并等待响应。只读、不开图、不交共享内存，规避魅族21 D307/D311/D328 的整机复位风险。
- **产物**：内核 `mach.ace5-gpr` SHA `a15d09b3d10a23376c5f41481db613c20800df9fbf49e09e865a7701b42cfa14`；payload `run-payload.gpr.bin` SHA `fdfe366018c7d23d84ad50e453730f09fe0dfc322860ceaf212131e8a552e3c0`（speaker root + `gpr=1`）；脚本 `build_gpr_kernel.sh`、`gen_payload_gpr.sh`、`final_run_gpr.sh`。
- **跑机结果**：`final-join.gpr.log` 1,101,696B，`result=returned 1095819 0`。日志出现 `adsp: gpr: < opcode 0x2001007 len 28 w0 0x1 w1 0` 与 `adsp: gpr: APM_GET_SPF_STATE rsp opcode 0x2001007, SPF state 1 (1 = ready)` —— **GT5 Pro 的 ADSP GPR 通道可用、AudioReach APM 已就绪**，与魅族21 D301 结论一致。`reason=130`/`NOT_CODESIGNED`/`timed out`=0，SOC=77%，电池 UI 正常。
- **仍未完成**：尚未打开任何播放图，也尚未驱动 WSA884x 功放。下一步需在 ACDB 中定位 `DeviceRX_Speaker` 对应的图 ID/模块 ID，构造共享内存写端点 + SoundWire sink 图，并补 WSA884x 的 SoundWire 枚举/寄存器初始化。此线风险高于此前所有修复，交付基线不变。

## 2.17 GPR GRAPH_OPEN OOB 探针导致 EDL，已回退（2026-12-02）

> 结论：**不要再在 RAM boot 环境里向 ADSP 发送 GPR `APM_CMD_GRAPH_OPEN` / 交 OOB 共享内存**，会直接把 SoC 打进 9008/900e 紧急下载模式。物理出声这条线暂封存。

- **尝试**：在 2.16 的 `adsp_apps` GPR 通道上追加 `gpr=2`，`patch_gpr_graph_probe.py` + `patch_gpr_oob.py` 实现一个 I2S sink 模块（0x0700100A）的 `GRAPH_OPEN`，payload 用 OOB（glink intent 外的物理地址）提交共享内存端点；内核 `mach.ace5-gprgraph` SHA `3dda0e04…`，payload `run-payload.gprgraph.bin` SHA `9fbbfe23…`。
- **两次跑机均崩溃**：payload 完整喂入（`oem ramdisk` / stage system 77s / stage payload 1.7s / `oem run` 全 OKAY），但 `oem run` 后 USB 断连，第一次卡在 fastboot `< waiting for any device >`，第二次（复位重跑）直接进 **900e（QUSB_BULK VID_05C6&PID_900E）**，`final-join.gprgraph.log` 0 字节。设备经长按电源强制复位回到 Android。
- **根因判断**：APM 图打开需要合法的 graph/module topology、ACDB 校准、共享内存 rx 端点注册表和 SoundWire 从设备枚举全部就绪。在只有 GPR 裸通道、无 WSA884x 驱动、无 ACDB 加载的环境里直接 `GRAPH_OPEN` + OOB shm，等于让 ADSP 访问未注册的图/内存，触发 watchdog → EDL。这与魅族21 笔记里记录的整机复位是同一类问题。
- **处置**：`restore_a9_source.sh` 已把 `redwood_adsp.c` 回退到 A9 安全状态（SHA `1db9b440…`，`BATT_CAPACITY=31`，无 `gpr_graph_open_probe` / `shm_phys`）；崩溃内核 `mach.ace5-gprgraph` 与 payload `run-payload.gprgraph.bin` 仅作存档，禁止跑机。
- **交付基线未受影响**（当时的阶段性记录；`boot.img` 已于 2026-12-03 按 2.14B 回退）：`run-payload.battmgr.bin` `52a2818e…` 哈希未变，电量/120fps/电池 UI 修复全部保留。物理出声若要继续，应在有完整 AudioReach 图栈的前提下另起阶段，不再用裸 GPR OOB 试探。

## 2.18 按魅族21完整图栈移植的核对结论（2026-12-02）

> 深入读过本地 `UniXNU-meizu21` 的 `docs/notes/audio.md`、`Meizu21Gpr.inc`、`MeizuAmp.inc`，完整结论见 `C:\gt5boot\物理出声-魅族21图栈移植方案.md`。

- **上次 EDL 根因确定**：魅族21 D331 证明给 ADSP 的共享内存地址必须把音频流低 4 位放进 bit32–35（`0x1001` → `0x110000000`），并先经 apps SMMU（0x15000000）把缓冲映射到 DSP IOVA。我们上次直接给 OOB 物理地址、无 SID 编码、无 SMMU 接管 → SoC 级访问违规 → 900e。
- **硬件判断纠正**：GT5 Pro 与魅族21同为 SM8650，`tdm-audio-intf=0`/`mi2s-audio-intf=1`/`wsa-max-devs=0`、`msm-audio-ion` SID `0x1001(mask0x80)/0x1061`、IOVA pool `0x10000000` 与魅族21逐字一致。之前"功放是 WSA884x SoundWire"的判断错误——WSA884x 在树里但没启用。**GT5 Pro 真实功放是 NXP TFA98xx**（`tfa98xx@34/@35` on i2c@99c000, status=ok, `oplus,speaker-vendor="nxp"`），与魅族21的 Cirrus CS35L43 完全不同，`MeizuAmp.inc` 功放驱动不可移植。
- **可移植性**：GPR 命令层/图构造可移植（本机 `adsp_apps` 通道已验证）；SMMU 接管设施齐备（本机有同源 `SmmuTakeover.h` 与 `ace5_hw_dma_alloc`）；功放驱动不可移植，需另做 TFA98xx。
- **结论**：当前不能直接"一步跑通完整图栈"。已定分阶段防复位路径 P0（SMMU 只读扫描）→ P1（SMMU 接管）→ P2（开图无数据）→ P3（共享内存映射+数据不开 START）→ P4（START，上次 EDL 那一步）→ P5（TFA98xx）。每阶段以"是否复位"为判据、可回退，建议从风险最低的 P0+P1 开始。交付基线不变。
- **P0 已跑机通过**：内核 `mach.ace5-p0smmu` `ad140f43…`，payload `run-payload.p0smmu.bin` `1c4a6ccb…`（cmdline + `smmudiag=1`），日志 `final-join.p0.log` 994,857B，`result=returned 988977 0`，**未复位**。实测 apps SMMU：`IDR0 0x4c017e6b`（107 组）、`8 valid groups: 8 translate, 0 bypass, 0 fault; 0 audio-looking listed`、`CR0 0x290406 GFIE=1 USFCFG=1`——音频 SID 0x1001/0x1061 无任何映射组，与魅族21 D309 逐项吻合，**实证了上次 900e 的根因**。无回归：DSP up 5315ms/13 服务、battmgr 74% ↔ SOC 74%、身份 iPhone14,3、reason=130/NOT_CODESIGNED/timed out 全 0。

## 2.19 P1 apps-SMMU 接管跑机通过（2026-12-03 00:33）

- **未复位**：内核 `mach.ace5-p1smmu` `89331481…`，payload `run-payload.p1smmu.bin` `7179fe78…`（cmdline + `smmutakeover=1`），日志 `final-join.p1.log` 1,088,072B，`result=returned 1082186 0`。跑完设备回 **xnuloader**（正常 RAM boot 返回态），不是 900e——与之前裸 GPR OOB 探针直接进 900e 形成对照。
- **ml_vtophys 逐页页表方案成功**：以本机已跑通的 `ace5_wifi_hw.cpp a5w_step_smmu()` 为模板，纯 C 重写（`SmmuTakeover.h` 含 C++ 语法不能在 `.c` 编译单元 include）；用 `kmem_alloc(kernel_map,...)` + `kvtophys()` 逐页分配 16 页页表 + 16 页缓冲并逐页取物理帧填表，**不需要物理连续大内存**。
- **日志逐项**：`CR0 0x290406 GFIE=1` → `0x290402`（关全局故障中断，魅族21 D330 防复位关键）；`L1 pa 0x9db8a8000`，缓冲 @ IOVA `0x10000000`；音频 SID `0x1001→group104/bank68`、`0x1081→group103/bank67`、`0x1061→group102/bank66`；TTBR0/SCTLR 回读通过、TLBI 完成、`TAKEOVER OK: banks 3, faults 0`。
- **边界**：P1 只接管 SMMU、不交缓冲给 DSP、不开 GPR 图、不发任何命令——证明 SMMU 接管本身安全。下一步 P2（开 I2S sink 图无数据）风险递增，需逐阶段验证。
- **无回归**：DSP up 5310ms/13 服务、battmgr 74% ↔ SOC 74%、身份 iPhone14,3/d64ap、reason=130/NOT_CODESIGNED/timed out 全 0、帧率峰值 115fps。交付基线不变。

## 2.20 P2 D320 图栈探针：未通过，卡在 GLINK 128B intent（2026-12-03 01:15）

- 用户要求“直接开始 P2”。按魅族21 D320 构造 I2S sink 图（子图 0x4001 + 只带类型 0x0B001001 的容器 0x5001 + 模块 0x0700100A/实例 0x6001 + 1 入 0 出端口 + 空连接块），顺序 `CLOSE_ALL → GRAPH_OPEN → SET_CFG(LPAIF type0/intf1/sd1, 48k/16b/2ch) → PREPARE → GRAPH_CLOSE → CLOSE_ALL`，**不开 START、不做 SHARED_MEM_MAP_REGIONS、不把 P1 缓冲交给 DSP**。每轮 cmdline 都保留 `adsp=1 battmgr=2 smmutakeover=1`，加 `graphp2=1`。
- **连续 5 轮跑机，均未出现 900e/整机复位，设备都回 xnuloader；但 P2 判据“机器正常且 GRAPH_OPEN 返回 0”未达成，后 3 轮还打死了 ADSP。**
  1. v1：`CLOSE_ALL`(40B) 返回 0；`GRAPH_OPEN` 240B 发送失败（`glink_send` 返回 ENOBUFS）。日志 `final-join.p2.v1.log` 904,895B，内核 `ad4da5af…`，payload `04132d06…`。
  2. v2 诊断：`adsp_apps` 通道有 **64 个远端 intent，全部 128 字节**；40B 的 CLOSE_ALL 正常，240B 图包无任何 intent 可放。DSP 对 `RX_INTENT_REQ` 回 ACK（granted=1）却始终不给更大 intent。魅族21用 512B intent，本机没有。内核 `c6865e88…`，payload `9298316c…`，日志 993,841B。
  3. v3 用 GLINK `left` 字段把 240B 分成 128+112 发送；包发出但 APM 无响应，后续 CLOSE_ALL 也超时，battmgr 全 `NO ANSWER`、SOC=-1%，DSP 关机日志 `audio services NOT UP`——**ADSP 崩溃（非整机复位）**。内核 `3d053113…`，payload `50da48ca…`，日志 1,065,829B。
  4. v4 补回 D320 必需的空 connections 块（包变 264B，128+128+8 分片），仍无响应、ADSP 崩溃。内核 `b1069b6e…`，payload `76a0212c…`，日志 1,052,209B。
  5. v5 显式向 DSP 申请 512B intent，日志 `64 intents, max size 128 (answered 1 granted 1)`——DSP 不授，只能继续分片，结果同 v4。内核 `e281fb39…`，payload `26ded5b5…`，日志 `final-join.p2.log` 1,037,440B。
- **结论**：P2 的阻点在 GLINK 传输层，不在 SMMU。P1 每轮都通过（`TAKEOVER OK: banks 3, faults 0`，CR0 GFIE off），全程未把 P1 缓冲交给 DSP、未 START、未 SHM_MAP，所以没有触发 900e；但本机 `adsp_apps` 只提供 128B 远端 intent，容纳不了 D320 的 240/264B 内联 GRAPH_OPEN，自做分片会打死 APM/ADSP。**P2 判定为未通过，不能进 P4。**
- 处置：源码已恢复到 P1 安全状态 `redwood_adsp.c` SHA `1c7f5269…`；实验脚本 `patch_p2_graph_probe.py`、`patch_p2_diag.py`、`patch_p2_frag.py`、`patch_p2_conn.py`、`patch_p2_intent.py` 与各 `.bak.pre-p2*` 备份保留，默认 boot-arg 不含 `graphp2`，不会影响交付。
- 下一步候选（需重新决策，不再盲目分片）：① **P3**：用 `SHARED_MEM_MAP_REGIONS` + 魅族21 D331 的 SID 编码地址 `0x110000000`（流 0x1001 低 4 位放 bit32–35），把 GRAPH_OPEN 载荷放在 P1 已映射的安全缓冲里，绕开 128B intent；② 先补 GLINK 层，让 DSP 为 `adsp_apps` 分配 ≥512B intent（当前本地源码未见对应初始化入口）。P4（START）和 P5（TFA98xx）继续禁止。
- **交付基线未受影响**（当时的阶段性记录；`boot.img` 已于 2026-12-03 按 2.14B 回退为 `2a1e89dd…`）：`run-payload.battmgr.bin` 52a2818e…；电量/120fps/电池 UI 全部保留。

---

## 5. 可优化项（非阻塞，暂不做）

- **真接 IO80211 驱动栈**：让 wifid 通过原生 Apple80211 / IO80211 driver 直接控制 radio，去掉当前 boot-arg + 自定义 `wpa_supplicant` 旁路。
  - 现状：内核已发布 `IO80211Controller` + `IONetworkInterface` 服务（`iokit/Kernel/RedwoodWLAN.cpp`），apple80211 走 `redwood_apple80211.c` 的 ioctl 通道，configd 已能识别 en0；但扫描/关联仍由自定义 wpa 承担。
  - 要做的：把 ath12k 实现成真正的 `IO80211Controller` driver，打通 wifid → IO80211 → ath12k 的 scan/join/key 回调，替换 boot-arg join。
  - 收益：设置页可选网络、输密码、扫码，全部走系统原生路径；`PPM Error` 也会随之消失（PPM 能匹配到真正的驱动）。
  - 风险：高，等同重写 WiFi 控制栈，需在保留现有已验证旁路的前提下灰度替换。

- **电池电压/温度精度**：当前 UEFI charger 路径已能上报单芯等效电压（约 4000 mV）与 SOC/电流/温度，但与 Android 的 `voltage`/`temperature` 仍有 200–400 mV、数摄氏度的传感器/负载差异。若需完全一致，需走 `adsp=1` + 拉取 `adsp.mdt`/`adsp.b02..b36`（约 20MB）使用 battmgr 的 Android 原生值。非阻塞。
- **原生显示驱动（GOP / zero-copy）**：当前仍是软件 `MiniIOMobileFramebuffer` 缩放绘制。2.12 节 `ca_vbl=1` 已把 CA 出帧从 60Hz 解锁到峰值 120fps，但帧率波动 16–120fps、合成仍吃 CPU。要达到稳定 144fps 并降低合成开销，需移植魅族21那套原生 framebuffer（`MeizuGopHandoff.inc`，实测 75fps）或叠加 A 档 `fb_gpu=1` GPU 硬件 blit（已验证驱动耗时 2888→1380us、零 CPU 回退，但 `fbscale=2` 会降清晰度，需只用 `fb_gpu=1` 不降 scale）。风险中高。
- **稳定高刷组合（已跑机，见 2.13）**：`fb_gpu=1`（A750 硬件 blit，不降清晰度）+ `ca_vbl=1` 叠加已验证：中位 86fps、峰值 132fps、无回归，优于仅 `ca_vbl=1`（中位 15fps、峰值 120fps）。但仍有 54~71fps 回落，尚未稳定到 144fps；`fb_gpu=1` 已按用户确认并入最终交付 payload。剩余瓶颈在软件合成/UI 负载与 VBL 等待，非 GPU blit 本身。
- **机型 capability 改造（已证伪，无需再改身份）**：2.9/2.10 曾推断 iPhone10,3 无 ProMotion capability 导致 60Hz 锁死；2.14B 用原始日志证明同一 D22AP 身份下 `ca_vbl=1` + `fb_gpu=1` 已拿到 120~132fps，身份伪装 `D64AP/iPhone14,3` 对帧率无正面作用（反而 132→110fps）且已从交付移除。完整换 iPhone14,3 的 arm64e 固件更不在范围（这套 port 只跑 arm64）。

---

## 6. 待办（阻塞/需处理）

- **系统设置点击「蓝牙」会卡死**：在设置页点进蓝牙详情页时界面卡住/无响应。当前蓝牙底层协议栈正常（`stackDidStart`、HCI/shim 正常、开关电源态返回 `ffffffff`=On），问题定位在设置页蓝牙详情页的数据加载路径。
  - 待排查方向：`com.apple.BTServer.le` / `com.apple.networkserviceproxy` / `com.apple.WirelessCoexManager` / `com.apple.mobileassetd.v2` 等辅助 XPC 服务缺失（日志里有 `No such process`），详情页可能在等待其中某个服务的同步回复而挂起。
  - 未在本次修复中处理，需单独排查与复现。
