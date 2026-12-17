#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source out-pipa/env.sh
cd out-pipa

sha256sum -c <<'SUM'
ad4bc5e4e496a1c1a263fcc5738c7dd745688b3ae19d9ce255ecfc365a359fa9  reference/boot.img
5e521ac5dd20f65db270f6dd57063981d79ba672c1e63ec85f3f51d9cf88563a  reference/vendor_boot.img
bb04d9f7f8c66fd79cc778edae93b1736310d0bf6fcde26f3fa732542f04f5ed  reference/vendor_dlkm.img
SUM

for option in RUST ASHMEM MODULE_SIG_FORCE QCOM_BAM_DMA CRYPTO_DEV_QCE; do
  grep -qx "CONFIG_${option}=y" dev/.config
done
if grep -qx "CONFIG_KSU=y" dev/.config; then
  echo "ERROR: CONFIG_KSU is still enabled!" >&2
  exit 1
fi

gzip -t dev/arch/arm64/boot/Image.gz

# Prepare signed vendor_dlkm modules
dist="dist/$GPU_PROFILE"
rm -rf dlkm "$dist" verify
mkdir -p dlkm/lib/modules "$dist" verify

cp dev/drivers/clk/qcom/videocc-sm8250.ko dlkm/lib/modules/
cp dev/drivers/media/platform/qcom/venus/venus-core.ko dlkm/lib/modules/
cp dev/drivers/media/platform/qcom/venus/venus-dec.ko dlkm/lib/modules/
cp dev/drivers/media/platform/qcom/venus/venus-enc.ko dlkm/lib/modules/
cp external-drivers/camera/camera.ko dlkm/lib/modules/

chmod 0755 dlkm dlkm/lib dlkm/lib/modules
chmod 0644 dlkm/lib/modules/*.ko
for ko in dlkm/lib/modules/*.ko; do
  dev/scripts/sign-file sha512 dev/certs/signing_key.pem dev/certs/signing_key.x509 "$ko"
done

cat > vendor_dlkm_file_contexts <<'FC'
/vendor_dlkm(/.*)? u:object_r:vendor_file:s0
FC

mkfs.erofs \
  -zlz4hc,9 \
  -T 1230768000 \
  --all-root \
  --mount-point=/vendor_dlkm \
  --file-contexts=vendor_dlkm_file_contexts \
  -U 9ab8f695-5943-4559-81df-5ec53e092d99 \
  "$dist"/vendor_dlkm.img \
  dlkm

fsck.erofs --extract=verify/vendor_dlkm "$dist"/vendor_dlkm.img

python3 - <<'PY'
from pathlib import Path
import os, gzip, shlex, subprocess

def unpack(img, d):
    return shlex.split(subprocess.check_output(
        ['unpack_bootimg', '--boot_img', img, '--out', d, '--format=mkbootimg'],
        text=True
    ))

kernel = 'dev/arch/arm64/boot/Image.gz'
dtb = 'dev/arch/arm64/boot/dts/qcom/' + os.environ['PIPA_DTB']
dist = Path('dist') / os.environ['GPU_PROFILE']
cert_der = Path('dev/certs/signing_key.x509').read_bytes()
raw = gzip.decompress(Path(kernel).read_bytes())

assert raw[56:60] == b'ARM\x64', "Invalid ARM64 Image magic"
assert cert_der in raw, "Kernel signing certificate not embedded in Image!"

for line in Path('dev/.config').read_text().splitlines():
    if line.startswith('CONFIG_EXTRA_FIRMWARE='):
        for name in line.split('"')[1].split():
            assert Path('firmware-pipa', name).read_bytes() in raw, f"Missing builtin fw: {name}"

for part, flag, file, output in [
    ('boot', '--kernel', kernel, '--output'),
    ('vendor_boot', '--dtb', dtb, '--vendor_boot'),
]:
    a = unpack('reference/' + part + '.img', 'verify/ref_' + part)
    a[a.index(flag) + 1] = file
    target = dist / (part + '.img')
    subprocess.run(['mkbootimg', *a, output, target], check=True)
    d = 'verify/' + part
    b = unpack(target, d)
    assert Path(b[b.index(flag) + 1]).read_bytes() == Path(file).read_bytes()
    ram_name = '/ramdisk' if part == 'boot' else '/vendor_ramdisk'
    assert Path(d + ram_name).read_bytes() == Path('verify/ref_' + part + ram_name).read_bytes()
    print(f"Verified {target}: {Path(target).stat().st_size} bytes")

# Verify extracted vendor_dlkm modules match signed dlkm modules byte-for-byte
expected_kos = {'camera.ko', 'venus-core.ko', 'venus-dec.ko', 'venus-enc.ko', 'videocc-sm8250.ko'}
extracted_kos = {p.name for p in Path('verify/vendor_dlkm/lib/modules').glob('*.ko')}
assert extracted_kos == expected_kos, f"Unexpected vendor_dlkm modules: {extracted_kos}"
for name in sorted(expected_kos):
    assert Path('verify/vendor_dlkm/lib/modules', name).read_bytes() == Path('dlkm/lib/modules', name).read_bytes()
print(f"Verified {dist}/vendor_dlkm.img: {(dist / 'vendor_dlkm.img').stat().st_size} bytes")
PY

python3 check-modules.py
if [ -f ksu-lkm/kernelsu.ko ]; then
  cp ksu-lkm/kernelsu.ko "$dist"/kernelsu-lkm-pipa-6.18.ko
  llvm-strip-20 --strip-debug "$dist"/kernelsu-lkm-pipa-6.18.ko
  chmod 0644 "$dist"/kernelsu-lkm-pipa-6.18.ko
  dev/scripts/sign-file sha512 dev/certs/signing_key.pem dev/certs/signing_key.x509 "$dist"/kernelsu-lkm-pipa-6.18.ko
fi
cp dev/.config "$dist"/kernel.config
(cd "$dist" && sha256sum boot.img vendor_boot.img vendor_dlkm.img $( [ -f kernelsu-lkm-pipa-6.18.ko ] && echo kernelsu-lkm-pipa-6.18.ko ) kernel.config > SHA256SUMS && sha256sum -c SHA256SUMS)
echo "GPU profile $GPU_PROFILE packaged in out-pipa/$dist"
