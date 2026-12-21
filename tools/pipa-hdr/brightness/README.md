# Pipa 内屏 HDR 亮度

独立的 KernelSU 模块，使用 Hybrid Mount 覆盖
`/vendor/etc/displayconfig/display_id_0.xml`。仅适用于本机 ACK ROM 的原始配置
（安装脚本校验 SHA-256）或已安装的相同配置。继续保留上级目录的 Composer 模块。

参数来自设备上内容相同的两份 vendor XML，显示 ID 为
`4630946808805831297` 和 `4630946922172900481`。
保留原有 1、450、550 nit 三点，采用两份 XML 中的 2.25 倍目标比例和 0% 面积门槛。
小窗 HDR 也可能触发提亮。开启 HBM，沿用原厂 6001 lux 阳光门槛和 0.49975574 过渡点，低电量放行保持关闭。
目标比例作用于框架的亮度模型，实际亮度受上限和系统策略限制。

运行 `./pack.sh` 后用 KernelSU 安装仓库下的
`out-pipa/dist/hdr-module/pipa-hdr-brightness.zip`，重启生效。
系统应从 display_id_0.xml 加载配置，且 dumpsys display 中
mSdrToHdrRatioSpline 包含两个 2.25。若要回退，禁用 pipa_hdr_brightness 后重启。

设备解锁且已安装 local.pipa.hlgprobe 时运行 `./test.sh 10257`。
参数是这台平板上测试视频的 MediaStore ID。脚本先采样移除传递函数的对照组，
再采样保留 HLG 的实验组。对照组使用同一段 HLG 码流，不能作为标准 SDR 参考片。
检查实时 dataspace、屏幕与 SDR 亮度、背光，以及两组各 420 帧的播放日志。
SurfaceFlinger 的 HDR events 是历史记录，旧条目不能代表当前帧。

## 实机复测

v1.1 关闭 highBrightnessMode 时，框架读取了映射，运行中的控制器仍为
mHbmData=null，两组背光均为 130。v1.2 开启后，HLG 阶段
mIsHdrLayerPresent=true，mHbmMode=hdr(0.06798654)。
逐秒采样的背光请求从 125 升至 278，退出约 5 秒后恢复至 125。
mSdrScreenBrightness 全程为 0.030549897。数值取自背光 sysfs 和
DisplayManager，未使用亮度计。自动亮度和环境光会影响复测的起始值。
