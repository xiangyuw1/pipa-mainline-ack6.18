# Pipa：Wi-Fi 休眠唤醒超时后无法重新关联

状态：2026-12-24 确认复发。两次均先记录 WoW 唤醒超时，再出现 RDDM；第二次还确认固件重启失败，驱动将无线设备置为离线。已修改唤醒和恢复路径，待真机验证。首次超时的原因尚未确定。

设备日志日期：2026-12-23 至 2026-12-24（平板本地时间，UTC+8）。pipa，系统 `OS4.0.8.0.XPZCNXM`，内核 `6.18.68-android16-6-g3a452cfdd7ca-Elaina-4k+`，`ath11k_pci`，QCA6390 hw2.0，固件 `0x10121492`。下列秒数为各自启动的内核日志时间戳。

## 故障启动 `326b231f`

Wi-Fi 开关已开、能扫描热点，但连接时提示认证失败。单独关闭再开启 Wi-Fi 未恢复，重启平板后恢复。系统记录 `AUTH_FAILURE_TIMEOUT`，不能仅凭界面提示判断密码有误。

| 秒 | 证据 |
| ---: | --- |
| 41.665 | `wlan0: associated`，启动后曾成功关联。 |
| 73.802 | 首次记录到 `DRV fast resume complete`。 |
| 80.871 → 80.972 | `s2idle` 退出后约 101 ms 再次进入休眠。 |
| 84.202 | `timed out while waiting for wow wakeup completion`，随后 `failed to wakeup from wow: -110`。 |
| 84.354 起 | `ieee80211 phy0: PM: failed to suspend async: error -16`，日志中共 6 次。 |
| 86.311 | `firmware crashed: MHI_CB_EE_RDDM`，随后 `Uploading coredump`。 |
| 90.858 起 | `failed to wakeup from wow: -11`，随后多次 WMI 请求失败。 |
| 112.855 | `cannot restart radio 0 that hasn't been started`。 |
| 229.801–597.837 | 14 次 `wlan0: authentication with <mac> timed out`，包括重新开关 Wi-Fi 后的尝试。 |

采样时系统休眠成功 6 次、失败 9 次。系统总失败次数不能全部归因于 Wi-Fi。以上是日志顺序，不能据此认定快速重入导致固件崩溃。

## 重启对照 `1b41dcd4`

01:56 复查，运行约 1128 秒，`wlan0` 为 `up`。系统休眠成功 2 次、失败 1 次。1072.336 秒有 `DRV fast resume complete`，1072.709 秒为 `Abort: Pending Wakeup Sources: NETLINK`。当时保留的内核日志中未见 WoW 唤醒失败、`phy0` 休眠失败、固件崩溃或关联认证超时。不能把这次 `NETLINK` 中止算作同一故障。

## 复发启动 `c97b347b`（2026-12-24）

14:29 采集时 Android Wi-Fi 已开启但未连接，`wlan0` 为 `DOWN`，PCI 端点为 `D3cold`。休眠统计成功 844 次、失败 117 次，最后失败设备为 `alarmtimer.0.auto`。未切换 Wi-Fi 或重启。

`qcom_stats/pipa_sleep` 第 721 条记录开始于 04:00:26，空闲约 2.293 秒。此前 720 条中有 678 条记录了 WoW 返回值，全部成功，最长 19.278 ms，CE2（WMI 接收）和 CE3（发送）均有中断。其余 42 条没有 WoW 结果，不计入成功次数。

| 序号 | 唤醒 IRQ | fast | handoff / restore / reclaim | mhi_ret | wow_ret | wow_us | CE2 / CE3 中断增量 |
| ---: | --- | ---: | --- | ---: | ---: | ---: | --- |
| 720 | 128（RTC） | 1 | 0 / 0 / 0 | 0 | 0 | 10612 | 1 / 1 |
| 721 | 232（PCIe 共享） | 1 | 0 / 0 / 0 | 0 | -110 | 3063800 | 0 / 0 |

两次均为 `sta_up=1`、`wow_flags=48`、`mhi=4`（进入休眠前为 M2）。第 721 条无 `wow_reason`，`wow_early` 和 `wow_initial` 均为 0。IRQ 232 是前 721 条中首次出现，`/proc/interrupts` 显示由 `PCIe PME, aerdrv, PCIe bwctrl` 共用，不能只凭日志里的第一个名称认定是网卡发起的 PME。

| 秒 | 证据 |
| ---: | --- |
| 3737.430 | `wlan0: associated`。 |
| 3779.004 → 3780.351 | 上次 RTC 唤醒退出后约 1.347 秒再次进入 `s2idle`，不同于首次故障的 101 ms。 |
| 3780.493 → 3783.719 | IRQ 232 唤醒，随后等待 WoW 完成超时 `-110`。 |
| 3785.707 → 3787.517 | 首次 `MHI_CB_EE_RDDM`，随后请求硬件重启，MHI 重新上电，读到固件版本。 |
| 3787.629 | 恢复阶段打印的旧 CE3 发送环（id 35）`hp=52, cur tp=48`，相差一个描述符。CE2 状态环（id 82）`tp=hp=1776`。这不是超时瞬间的快照，不能据此确定未消费的是哪条命令。 |
| 3790.437 → 3797.804 | 第二次 `MHI_CB_EE_RDDM`，随后 QMI `wlan mode request (mode 0)` 超时，固件启动及驱动重建失败。 |
| 3797.964 | `pipa: recovery failed, radio offline until reboot`，随后 mac80211 报 `Hardware became unavailable during restart`。 |
| 3809.479 → 3812.634 | 先后首次出现 `D3hot`、`D3cold` 转 D0 失败，晚于离线，不是本次最早异常。 |

`4307305e9` 的 `ath11k_pipa_recovery_failed()` 在重建失败后关闭硬件并设置 `pipa_offline`；`ath11k_mac_op_start()` 随后返回 `-ENODEV`，普通 Wi-Fi 开关无法解除。`pipa_mhi_fast_resume()` 在 M2 分支发起唤醒但不等待 M0，`mhi_ret=0` 不代表 WMI 已可用。下一步要区分设备未就绪、CE 未消费发送描述符和中断未送达，不能仅凭一次共享 IRQ 判定根因。

## 修复与真机验收

- Pipa DRV 快速恢复在重放 MHI 事件后，最多等待 1 秒让主机进入 M0，再用最多 100 ms 核对设备 `MHISTATUS`。未就绪时不发送 WoW 唤醒命令。已连接和空闲两条路径共用 `ath11k_core_resume_wow()`，持有 MHI 唤醒引用及 PCIe L0 直到 WoW 返回，失败也释放。
- Pipa 复位由 `reset_work` 统一处理。每轮上电后等待新的 QMI 服务及 `FW_INIT_DONE`；上电、初始化或启动固件失败时最多再试一次。重试不重复拆除旧数据通道，不提前通知 mac80211。进入 CE/DP 重建后不再重试；重试耗尽或数据通道重建失败仍保留离线保护。
- 在已关联和未关联状态分别测试多轮 `s2idle`，覆盖 RTC、IRQ 232 和短间隔再次休眠。确认 `pipa_sleep` 的 `fast=1`、`mhi_ret=0`、`wow_ret=0`，唤醒后能扫描、关联和传输数据。若后续周期持续无法快速休眠，检查唤醒引用是否释放。只有 RTC 样本不能证明原问题已解决。
- 恢复测试应区分 `M0 wake failed` 和 `failed to wakeup from wow`。若发生固件重启，检查 `firmware rebuilt on attempt 1/2`（日志中的数字为实际次数）、`pdev 0 successfully recovered`（原先已开启的网卡），再确认重新关联及下一轮休眠。若第二次仍失败，预期出现 `radio offline until reboot`，不能出现无限复位。

## 下次复现时

1. 在切换 Wi-Fi 或重启前，记录启动 ID、`/sys/power/suspend_stats/` 和带时间戳的 `dmesg`，保留首次 WoW 超时前后及固件恢复阶段；分享前移除设备和网络标识。
2. 对照正常唤醒与短间隔再次进入 `s2idle` 的情况，核对 DRV、WoW、MHI 事件顺序，以及固件恢复后能否重新关联。单独出现 `-16` 或 Android 认证失败不足以判定复发。
3. 从 `/proc/mounts` 确认 debugfs 挂载点，及时保存其下 `qcom_stats/pipa_sleep` 和 `/proc/interrupts`。检查 `/sys/class/devcoredump/devcd*/failing_device`，只保留对应 Wi-Fi 端点的转储。本次采集时已无 Wi-Fi 转储。
4. 下版优先在发送 WoW 唤醒命令前和超时后、排队复位前记录 MHI 主机与设备状态、CE3 发送环和 CE2 状态环指针及 IRQ 增量。对比 RTC 和 PCIe 共享 IRQ 唤醒，避免只看重启后打印的旧环。
