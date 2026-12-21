# pipa HDR composer 模块（KernelSU）

把面板的 HDR10 / HLG / DCI-P3 / Display-P3 能力在开机时交给 SurfaceFlinger。

## 前提

需要同一棵树里的三个内核提交，缺一不可：

| 提交 | 作用 |
|---|---|
| `25a05477d` | 在 DPU1 connector 上挂 SDE `hdr_properties` / `ext_hdr_properties` blob |
| `537e06771` | 在 DSI connector 的 `EDID` 属性上写合成的 CTA-861 EDID（PQ + HLG + BT2020/ST2113 色域） |
| `2ff8744e4` | 补 `Colorspace` 枚举与 `HDR_OUTPUT_METADATA` 属性 |
| `fd68a8cfa` | 每个非 cursor plane 宣告 `1D LUT → 3x4 Matrix → 1D LUT` 色彩链路 |

设备上的 composer 是 drm_hwcomposer 的厂商分支。它只在 color-pipeline 模式打开
时才回答 `getColorModes()` / `getHdrCapabilities()`，而该模式要求 plane 暴露
`COLOR_PIPELINE` 属性，否则所有 plane 被拒、显示退回 headless。本模块负责打开的
就是那两个开关属性。

## 它做什么

`vendor.hwc.drm.*` 不是持久属性，且 composer 只在进程启动时读一次，所以写入时机
必须早于 `vendor.qti.hardware.display.composer` 服务启动：

- `post-fs-data.sh` → `apply.sh early`：在 post-fs-data 阶段用 KernelSU 的
  `resetprop` 写入属性（该阶段早于 `class_start hal`），并记录写入时刻。
- `service.sh` → `apply.sh late`：兜底重设属性；若发现 composer 进程的启动时刻
  早于属性写入时刻，重启 composer 一次（composer 的 `onrestart` 会连带重启
  surfaceflinger）。

不写任何分区，不动 vendor 镜像。

## 安装 / 校验 / 卸载

```sh
./install.sh install     # 推送 + 重启 + 自动校验
./install.sh verify
./install.sh uninstall
```

也可以用 `pack.sh` 打成 `out-pipa/dist/hdr-module/pipa-hdr.zip`，在 KernelSU 管理器
里刷入。变量 `PIPA_SERIAL` / `PIPA_ADB` 可覆盖设备序列号与 adb 路径。

校验通过的标志：

```
Display 0 color modes:
    ColorMode::NATIVE (0)
    ColorMode::BT2020 (10)
    ColorMode::DISPLAY_BT2020 (13)
    ColorMode::DCI_P3 (6)
    ColorMode::DISPLAY_P3 (9)
    ColorMode::BT2100_PQ (11)
    ColorMode::BT2100_HLG (12)
HWC Support: wideColorGamut=true hdr10plus=false hdr10=true hlg=true
Hdr Luminance Info:desiredMaxLuminance=417.7 desiredMaxAverageLuminance=417.7
activeMode={... resolution=1800x2880, vsyncRate=120.00 Hz ... hdrOutputType=SYSTEM}
```

`activeMode` 必须是真实面板模式。若出现 `1024x768@60`，说明 plane 的
`COLOR_PIPELINE` 没生效（内核不是上述提交），显示已经落到 headless。

## 已知边界

色彩链路目前只是宣告，没有落到硬件：composer 提交的 `DATA` blob 被 DRM core 接收
后丢弃，因为主线 `dpu_hw_dspp.c` 只实现了 PCC，DPU580 的 DSPP IGC/GC 还没接。
所以切换非 NATIVE 色彩模式或输出 HDR 画面时，硬件不会做对应的 gamma/矩阵变换。
补齐路线见 `out-pipa/notes-hdr-composer.md`。

关掉本特性：在 KernelSU 管理器里禁用模块后重启即可（属性随之消失，无需清理）。
