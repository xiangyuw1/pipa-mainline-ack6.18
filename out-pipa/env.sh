export ARCH=arm64 LLVM=-20
depdir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/deps/root/usr"
export PATH="$depdir/bin:$PATH"
export LD_LIBRARY_PATH="$depdir/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LIBCLANG_PATH=/usr/lib/llvm-20/lib/libclang-20.so.1
export RUST_LIB_SRC="$depdir/src/rustc-1.85.1/library"

# Select a distinct DTB so incremental builds cannot reuse the other profile.
export GPU_PROFILE=${GPU_PROFILE-stock}
case "$GPU_PROFILE" in
  stock) PIPA_DTB=sm8250-xiaomi-pipa.dtb ;;
  konabess) PIPA_DTB=sm8250-xiaomi-pipa-konabess.dtb ;;
  *) echo "Invalid GPU_PROFILE '$GPU_PROFILE' (expected stock or konabess)" >&2; return 2 ;;
esac
export PIPA_DTB
