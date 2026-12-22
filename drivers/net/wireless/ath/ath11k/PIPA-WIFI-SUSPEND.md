# Pipa：Wi-Fi 休眠唤醒超时后无法重新关联

状态：待排查。一次启动中确认故障，重启恢复，复查时未见同类故障复发。尚未确认根因或与 HDR 模块的关联。

设备日志日期：2026-12-23（平板本地时间）。pipa，系统 `OS4.0.8.0.XPZCNXM`，内核 `6.18.68-android16-6-g3a452cfdd7ca-Elaina-4k+`，`ath11k_pci`，QCA6390 hw2.0，固件 `0x10121492`。下列秒数为各自启动的内核日志时间戳。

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

## 下次复现时

1. 在切换 Wi-Fi 或重启前，记录启动 ID、`/sys/power/suspend_stats/` 和带时间戳的 `dmesg`，保留首次 WoW 超时前后及固件恢复阶段；分享前移除设备和网络标识。
2. 对照正常唤醒与短间隔再次进入 `s2idle` 的情况，核对 DRV、WoW、MHI 事件顺序，以及固件恢复后能否重新关联。单独出现 `-16` 或 Android 认证失败不足以判定复发。
