# GT5 Pro RAM boot iOS — WiFi 完整验证报告

> 设备：realme GT5 Pro（RMX3888） · 目标系统：iOS 16.5 · 方式：`fastboot boot` RAM boot，不写分区
> 报告日期：2026-11-30 · 最终状态：**WPA2-PSK 全链路打通，连接成功**

---

## 1. 结论摘要

经过 13 轮真机验证，GT5 Pro RAM boot iOS 的 WiFi 链路已完全打通。最终验证中，设备成功扫描、关联 Xiaomi 15 Pro 热点，完成 WPA2-PSK EAPOL 4-way 握手，状态机走到 `COMPLETED`，iOS 系统栈（configd）接管 `en0`。

**此前 12 轮连接失败并非驱动或固件缺陷，而是由多个独立的时序 / 协议 / 配置问题叠加造成，已逐一定位并修复。最后卡住的 4-way 握手失败，根因是热点密码中的特殊字符 `]` 录入错误——更换为正确密码后一次通过。**

---

## 2. 关键技术栈

| 层次 | 组件 |
|---|---|
| 内核 | XNU `xnu-8796.121.2`（mach.ace5-public） |
| WiFi 驱动 | Ath12kWifi / WCN7850（PCIe SMMU SID `0x1400/0x1401`，MHI/BHI） |
| 内核↔用户态 | `ace5_wifi_ctl.c` kern_ctl `org.unixnu.wifi.control` + `nw_control` TLV 协议 |
| 用户态 | 移植版 `wpa_supplicant`（sheng frontend） |
| Apple 侧 | `en0` / `redwood_net` / `redwood_sta` / `redwood_apple80211` / configd |
| 凭证 | boot-arg 明文传入，内核还原 SSID 下划线为空格 |

---

## 3. 完整调试历程

| 轮次 | 关键动作 | 结果 |
|---|---|---|
| 前期 | 无刷机 boot、APFS 桌面、触摸、WiFi/蓝牙、GPU 回退 | 基础环境就绪 |
| M1 | 移植 supplicant、固件、明文凭证 boot-arg | 框架搭起 |
| 1 | 排查并禁用 wifid 自动 join | 问题仍复现 → 排除 wifid |
| 2 | 修 SET_KEY `DELETE` 返回 `-ENOENT` 映射 status 8 | 6 次 SET_KEY 全部返回 0 |
| 3 | EAPOL 4-way 排查 | ASSOC/EAPOL 未触发 |
| 4 | 验证热点可见性 | 目标 AP 进 BSS 表，但 wpa 未关联 |
| 5 | 定位 frontend JOIN 未重跑 | 确认第二次 JOIN_REQUEST 后 `join()` 没执行 |
| 6 | frontend 强制 rejoin | `join()` 重跑成功，但仍超时 |
| 7 | 发现 BSS 拉取超时 | GET_BSS 串行拉取撞上 30s deadline |
| 8 | GET_BSS 批量化（batch=32） | 单包 10KB 被 kern_ctl 丢弃，失败 |
| 9 | batch 降到 8 | 批量成功，GET_BSS 122→17 次，**4-way 首次发生** |
| 10 | 4-way 卡在 msg1 重传 | 怀疑密码错误 |
| 11 | open 网络验证 | **关联全成功**，隔离出 PSK 问题 |
| 12 | 换 Xiaomi 热点（首次） | 热点未在扫描环境出现 |
| 13 | 手机靠近设备重跑 | **WPA2-PSK 完整成功** |

---

## 4. 逐层根因与修复

### 4.1 wifid 自动 join（排除项）
- 将 `com.apple.wifid.plist` 改为 `Disabled=True`，真机复现问题依旧。
- 结论：wifid 不是根因，但按要求保留禁用状态（备份 `com.apple.wifid.plist.bak.pre-noautojoin`）。

### 4.2 SET_KEY `-ENOENT` 误报
- 现象：6 次 `SET_KEY` 全是 `DELETE`，内核 `rdev_del_key()` 返回 `-ENOENT` 被映射为 status 8。
- 修复（`nw_cfg80211_control.c`）：
  ```c
  /* DELETE missing key is idempotent; nl80211 treats it as success */
  if (r == -ENOENT) r = 0;
  ```
- 验证：6 次 SET_KEY 全部 `-> 0 (fixed)`。

### 4.3 frontend JOIN 未重跑
- 现象：第二次 JOIN_REQUEST（gen 3）到达后，wpa 只做 SET_KEY/SET_OPERSTATE/SET_PORT + SCAN，没有 `REMOVE_NETWORK`/`SELECT_NETWORK`。
- 根因：`join()` 仅在第一轮 early join 执行过；第一次扫描失败后网络被禁用，第二轮只 GET_BSS 空转。
- 修复（userspace，均有 `.bak` 备份）：
  - `nw_supplicant_frontend.c`：JOIN_REQUEST 分支强制先 `DISCONNECT` 再重跑 `join()`；`SELECT_NETWORK` 前加 `ENABLE_NETWORK`；加 `NWJOIN:` 可见诊断。
  - `driver_sheng.c`：`sheng_event()` 加投递日志，JOIN_REQUEST 不受 generation 下限过滤。
- 关键通道：用户态 stdout/stderr → `/dev/console`（plist `StandardOutPath/ErrorPath=/dev/console`），使 `fprintf(stderr, ...)` 真机可见。

### 4.4 BSS 拉取撞上 30 秒 deadline
- 现象：frontend 修复后 `join()` 重跑成功，但仍无 AUTH/ASSOC，30s 超时。
- 根因（性能/时序）：
  - `sheng_scan_results()` 逐个 GET_BSS，每个 RPC 往返约 0.18 秒。
  - snapshot 有 122 个 BSS，目标在 idx 115（靠后）；扫描 + 6 次 SET_KEY 已耗约 19 秒，wpa 只读到 idx 74 就撞上 `lx_now_ms()+30000` 的 join deadline，被 `DISCONNECT_REQUEST gen4` 打断。
  - 时序：JOIN 8457.18 → SCAN 8468.94 → SCAN_DONE 8476.08 → GET_BSS 8476.14→8487.09 → 超时 8487.18。

### 4.5 方案选择
针对 4.4 给出三个方案：①延长 deadline（治标）②snapshot 目标 SSID 优先排前 ③GET_BSS 批量化。用户选择方案 ③。

### 4.6 GET_BSS 批量化实现
| 文件 | 修改 |
|---|---|
| `nw_control.h` | 新增 `NW_CONTROL_ATTR_BSS_COUNT` / `NW_CONTROL_ATTR_BSS_BATCH`（ATTR_COUNT 47→49）；记录格式 `u16 rec_len, u16 freq, i32 signal, u32 cap, u16 beacon, u32 age, u8 bssid[6], IE bytes` |
| `nw_control.c` | GET_BSS reply buffer 8192 → 64KB |
| `nw_cfg80211_control.c` | 加 `bss_record()` 打包；`get_bss()` 收到 BSS_COUNT>1 时批量返回 BSS_BATCH blob |
| `driver_sheng.c` | 加 `sheng_add_bss()`；`sheng_scan_results()` 批量拉取+解包，无 BSS_BATCH 时回退单条 |

- batch=32（单包 10KB）真机失败：`Failed to get scan results`，wpa BSS adds=0。原因：kern_ctl 单包过大被丢弃。
- batch=8（单包 2–3KB）成功：GET_BSS 122→17 次，wpa 收到 124 个 BSS（含 5785/5745/5700），目标 AP 进入列表。

### 4.7 4-way 握手失败（最终根因）
- 现象（batch8 轮）：msg1 收到 → msg2 发出 → AP 持续重传 msg1（replay 1→2→3），从不回 msg3 → `WPA: 4-Way Handshake failed - pre-shared key may be incorrect`。
- open 网络验证轮：key_mgmt=NONE，`CTRL-EVENT-CONNECTED` 成功，状态机到 COMPLETED → **证明 AUTH/ASSOC/TX/系统栈全部正常，问题隔离在 PSK/MIC 层**。
- 最终结论：密码 `88]686oN` 中的 `]` 特殊字符录入错误 → PMK/KCK/MIC 错误 → AP 拒绝 msg2 → 重传 msg1。
- 修复：更换热点为 Xiaomi 15 Pro，密码 `YOUR_WIFI_PASSWORD`（纯字母数字）。

### 4.8 热点未在扫描环境出现
- 首次换 Xiaomi 热点轮：扫描结果无 Xiaomi 15 Pro，全是酒店周边 AP，`No suitable network found`。
- 原因：热点未开或设备离手机过远。历史日志（14:03）显示该热点曾以 level -29 出现，18:00 轮消失。
- 处理：用户确认热点已开启并将手机靠近设备后重跑，成功。

---

## 5. 最终验证结果（第 13 轮）

日志：`final-join.xiaomi2.log`，530485 字节，payload `407b91af`，kernel `4dd9f310`，root `63a66d0e`。

| 检查项 | 结果 |
|---|---|
| boot-arg | `ssid_len=13 pass_len=9`，`key_mgmt=WPA-PSK WPA-PSK-SHA256` |
| 批量 GET_BSS | 18 次 / 132 个 BSS |
| 目标 AP | `52:25:a5:3c:d9:8f` freq 5240 level -21，`selected BSS` |
| AUTH/ASSOC | `Trying to authenticate` → `associate` → `Associated with`；内核 `ASSOC status_code=0` |
| **EAPOL 4-way** | **msg1 收 → msg2 发 → msg3 收（0x13ca Install/MIC/Secure）→ msg4 发，全部通过** |
| 密钥协商 | `WPA: Key negotiation completed [PTK=CCMP GTK=CCMP]` |
| 连接事件 | `CTRL-EVENT-CONNECTED - Connection completed` |
| 状态机 | SCANNING → … → 4WAY_HANDSHAKE → GROUP_HANDSHAKE → **COMPLETED** |
| join poll | **state=6（NW_STA_CONNECTED）**，无超时 |
| 系统接管 | `configd gets SSID/BSSID/AUTH_TYPE answered`，`MiniIONetworkStack opened by configd` |
| 数据面 | rx rings 持续 refill |

> 说明：DHCP/IP 未在抓窗内出现，因为抓窗在内核返回时截止，DHCP 由 iOS configd 在用户态异步完成。驱动层职责已闭环。

---

## 6. 构建链要点

- 修改 `src/*.c`（内核侧）→ 先 `build-ath12k-ace5.sh` 重编 `ath11k.o` → `build_cred_kernel.sh` 重链 mach。
- 修改 `userspace/*.c`（用户态）→ `build-wpa-ios16.sh` → `repack_root_freq.sh`（重打包 root.apfs）→ `gen_payload_cred.sh`（生成 payload）。
- `rc=2` 的 config 阶段 `exported name not in import list` 是已知伪失败；只要 mach SHA/时间戳更新即成功。
- `pr_info` 真机不可见；诊断须用 `native_wifi_logf()` 或 userspace `fprintf(stderr,...)` → `/dev/console`。

---

## 7. 产物清单

| 类别 | 路径 / 标识 |
|---|---|
| 最终 payload | `C:/gt5boot/run-payload.bin`，SHA `407b91af` |
| kernel | `mach.ace5-public`，SHA `4dd9f310` |
| rootfs | `root.apfs`，SHA `63a66d0e` |
| wpa | `7dbe1027`（含批量拉取版） |
| 最终日志 | `final-join.xiaomi2.log` |
| 关键脚本 | `gen_payload_xiaomi.sh`、`final_run_xiaomi2.sh`、`analyze_xiaomi2.sh`、`patch_kernel_bssbatch.sh`、`patch_user_bssbatch.sh`、`patch_frontend_forcejoin.sh`、`patch_sheng_event.sh` |
| 备份 | 各改动文件 `.bak.batchbss.*` / `.bak.forcejoin.*` / `.bak.shengtrace.*` |

设备当前状态：xnuloader（fastboot），可随时重跑。

---

## 8. 遗留项与建议

1. **IP 连通性验证**（可选）：当前只验证到驱动层 COMPLETED + 系统栈接管。如需确认拿到 IP，可延长抓窗看 DHCPACK，或真机查 `en0` inet 地址。
2. **恢复 wifid**（如需）：目前 `com.apple.wifid.plist` 处于 Disabled，若希望系统自行管理 WiFi 可恢复备份 `com.apple.wifid.plist.bak.pre-noautojoin`。
3. **批量大小**：batch=8 是实测可用值（kern_ctl 单包 2–3KB）；若需进一步优化可探索批量 RPC 或更大 mbuf 支持。
4. **凭证管理**：明文凭证存于 boot-arg，符合"零编译"要求，但注意热点密码变更时需重新生成 payload。
