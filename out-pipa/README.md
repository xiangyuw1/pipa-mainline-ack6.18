# Pipa GPU profiles

Run one build at a time from the kernel root. Both profiles share the
kernel build directory and module staging area.

| Command | GPU table | Output directory |
| --- | --- | --- |
| `bash out-pipa/build.sh` | Stock speed bins | `out-pipa/dist/stock/` |
| `GPU_PROFILE=konabess bash out-pipa/build.sh` | 683 / 610 / 510 / 410 / 335 MHz | `out-pipa/dist/konabess/` |

Use `GPU_PROFILE=stock` to override an exported profile. Each build replaces
the selected output directory and verifies the packaged images. The GPU
table lives in the DTB inside `vendor_boot.img`. The optional KonaBess
profile changes RPMh votes and DDR settings for bins 0 through 3. Its
stability depends on the individual device.

The scripts expect a prepared local build environment with LLVM 20, Rust,
Android boot image tools, EROFS tools, module utilities and the following
local inputs under `out-pipa/`.

- `deps/root/usr/` for local toolchain dependencies (see `env.sh`)
- `firmware-pipa/` for built-in firmware
- `external-drivers/camera/` for the camera module source
- `reference/` for boot, vendor_boot and vendor_dlkm images matching the
  checksums in `package.sh`

For a DTB-only build in an already configured tree, select either target.

```bash
source out-pipa/env.sh
make O=out-pipa/dev qcom/sm8250-xiaomi-pipa.dtb
make O=out-pipa/dev qcom/sm8250-xiaomi-pipa-konabess.dtb
```
