# 小米平板 6（pipa）HEVC Main 10 硬解与 ROM 适配

内核提交 `1dbd1a9ef` 修复了 Venus 解码器的 HEVC Profile 枚举。使用匹配的内核与 `vendor_dlkm.img` 后，现有 V4L2 Codec2 可以识别 Main 10，无需 KernelSU。要让系统播放器自动播放本次测试的 Dolby Vision 样片，ROM 还需处理基础层回退、High Tier 匹配和帧率取整。

## 内核改动与部署

[Venus 解码控件](../../drivers/media/platform/qcom/venus/vdec_ctrls.c) 在打开设备时读取 HFI 解码能力，按平台支持情况注册 `V4L2_CID_MPEG_VIDEO_HEVC_PROFILE` 菜单。这样用户空间可以在选择码流格式之前查询 Main 和 Main 10。没有对应能力的平台不会新增该菜单。

[pipa_defconfig](../../arch/arm64/configs/pipa_defconfig) 使用 `CONFIG_VIDEO_QCOM_VENUS=m`。当前 pipa 打包流程将签名后的 `venus-dec.ko` 放在 `/vendor_dlkm/lib/modules/`。只更新 `boot.img` 会继续加载旧模块。发布时应使用同一构建、签名匹配的内核与模块镜像，避免混用不同构建的产物。

验证时先禁用临时视频兼容模块并重启，避免运行时替换干扰判断。依次检查以下结果。

1. 对解码节点（实测为 `/dev/video0`）调用 `VIDIOC_QUERYCTRL` 查询 HEVC Profile，再用 `VIDIOC_QUERYMENU` 遍历有效菜单项。修复前查询返回 `EINVAL`，修复后可读到 Main 和 Main 10。
2. 用 `MediaCodecList` 查看 `c2.v4l2.hevc.decoder` 的 `video/hevc` 能力。实测 Profile 从仅 Main 变为 Main 和 Main 10。
3. 用普通 HEVC Main 10、Main Tier、3840×2160、60 fps 测试自动选码。实测可匹配硬解。单独用 Dolby Vision 样片测试会同时引入下面三项 ROM 变量。

## ROM 原生适配建议

以下为 ROM 维护者的集成建议。本仓库仅合入驱动和说明。实际源码目录、模块名和打包分区以目标 ROM 的构建配置为准。

### 1. 在播放器或媒体框架中选择兼容基础层

实测 NuPlayer 尝试创建 `video/dolby-vision` 解码器时失败。优先保留设备原生 Dolby Vision 播放路径。没有可用的对应解码器时，可在播放器选码处检查基础层，或在 ROM 的 MP4 提取器中实现受设备能力约束的回退。AOSP 的参考位置为 `frameworks/av/media/module/extractors/mp4/MPEG4Extractor.cpp`。

对已确认带有效 HEVC 配置（`hvcC`）、有基础层且无增强层的单层 Profile 8 视频，检查基础层兼容 ID。ID 1、2、4 分别对应 HDR10、SDR、HLG。本次只实测了 ID 4。回退时让轨道枚举和实际解码使用一致的 `video/hevc` 格式，从 HEVC 配置推导 Profile 和 Level，避免把 Dolby Vision 专用配置继续传作 HEVC 参数。保留原始采样、时间戳、旋转和基础层色彩信息。

不要对 Profile 5、双层、缺少 HEVC 配置或兼容性未知的内容强制改写 MIME。基础层回退不会渲染 Dolby Vision 动态元数据。自带解封装器的应用可能需要单独适配。

### 2. 在 V4L2 Codec2 中核实 High Tier 能力

Main 10 是 Profile，High Tier 是另一项约束。实测设备的 Codec2 只列出 Main Tier。相同的 4K60 Main 10 格式，指定 High Tier 5.1 时自动匹配失败，省略 Level 提示后能硬解原片。

检查 ROM 使用的 `v4l2_codec2/v4l2/V4L2Device.cpp` 中的级别枚举与映射，以及 `components/DecodeInterface.cpp` 的默认能力。对照硬件、固件和实测码率，按支持范围声明 High Tier。不要仅凭 Main 10 支持推断所有 High Tier 级别可用。测试插件只对 3840×2160 或宽高互换、最高 60 fps 的 Main 10 High Tier 5.1 在内存中的配置副本省略了级别提示，原始 VPS、SPS 和文件未改动。

### 3. 处理短片帧率取整

实测 `/vendor/etc/media_codecs_c2.xml` 的 HEVC 解码上限为每秒 1,944,000 个 16×16 块。3840×2160 每帧占 32,400 块，正好支持 60 fps。样片有 118 帧、时长 1.9461 秒，平均约 60.63 fps，Android 取整为 61 后超出匹配上限。

建议在选码阶段结合标称帧率和时间戳确认是否属于 60 fps 短片，仅修正能力匹配提示。测试插件将处理范围限定为上述 4K 尺寸、时长 1 到 4 秒、报告 61 fps、平均值在 60.5 到 61 fps 之间且比 60 fps 预期值多不到两帧的 HEVC 短片。该判断是启发式处理。保持播放时间戳不变，避免全局放宽吞吐量限制或将真实高帧率内容强制标成 60 fps。

## 实测结果与复测范围

测试设备为 pipa，ROM 为 `OS4.0.8.0.XPZCNXM`，内核为 `6.18.68-android16-6-g3a452cfdd7ca-Elaina-4k+`。下表使用修复后的驱动和临时媒体兼容插件，测试程序通过系统提取器和 MediaCodec 自动选码，统计 ImageReader 的 Surface 收帧。

| 样片 | 自动匹配的解码器 | 输入 / 解码 / Surface 收帧 |
| --- | --- | --- |
| 4K Dolby Vision Profile 8，HLG 基础层 | `c2.v4l2.hevc.decoder` | 118 / 118 / 118 |
| 4K HEVC 10 位 | `c2.v4l2.hevc.decoder` | 24 / 24 / 24 |
| 4K HEVC 8 位 | `c2.v4l2.hevc.decoder` | 24 / 24 / 24 |
| 1080p HEVC 10 位 | `c2.v4l2.hevc.decoder` | 24 / 24 / 24 |
| 720p H.264 | `c2.v4l2.avc.decoder` | 24 / 24 / 24 |

ROM 原生集成后，应在不加载临时插件的环境重复上述测试，再检查系统相册、音画同步、HDR 色彩、长片播放及跳转。当前仅验证解码和 Surface 收帧。ADB 下的 MediaPlayer 测试另有 `-1010` 回调，未确认系统相册是否会出现相同问题。

## 本地临时验证包

此前在测试工作区生成了 `out-pipa/dist/video-fix/pipa-venus-video.zip`。该包、插件和辅助脚本未随内核提交分发。测试包校验 ROM、内核、媒体库和模块版本，通过后在 Venus 空闲时加载签名驱动，并临时挂载 MP4 兼容插件。更新 ROM、媒体 APEX 或内核后需重新核对版本。

使用该包时，可检查 `/data/adb/modules/pipa_venus_video/video.log` 末尾是否有 `Pipa video active`。禁用或卸载该 KernelSU 模块并重启可撤销临时挂载和运行时模块替换。已刷入的分区镜像不会随之回退。

保留了本地辅助文件的测试工作区可从仓库根目录依次执行以下命令。第一步需要已构建的 out-pipa 树、匹配的签名密钥及原有 dlkm 模块，第二步使用 Linux NDK r29、g++ 和 AArch64 binutils，第三步使用 SDK 36、Java 11 以上及连接平板的 ADB。

```sh
bash tools/pipa-video/kernel.sh
bash tools/pipa-video/build.sh
ADB=adb.exe bash tools/pipa-video/verify.sh
```

本地插件接口头文件来自 [AOSP MediaExtractorPluginApi.h](https://android.googlesource.com/platform/frameworks/av/+/refs/heads/main/include/media/MediaExtractorPluginApi.h)，将平台私有的 `status_t` 替换为等价的 NDK 可用类型。
