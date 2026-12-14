#!/usr/bin/env bash
set -euo pipefail

platform=${1:?usage: build-libsignal-ffi.sh linux-amd64|linux-arm64|darwin-arm64|source}
workspace=$PWD
upstream="$workspace/upstream"
publisher="$workspace/publisher"
dist="$workspace/dist"
revision=904c8dc8216073b078a5f2f5090e3da8382e6a92
version=0.106.1
mkdir -p "$dist"
cd "$upstream"
source_git() {
  git -c "safe.directory=$upstream" "$@"
}
test "$(source_git rev-parse HEAD)" = "$revision"
test "$(cat rust-toolchain)" = 1.98.1

case "$platform" in
  linux-amd64) target=x86_64-unknown-linux-gnu ;;
  linux-arm64) target=aarch64-unknown-linux-gnu ;;
  darwin-arm64) target=aarch64-apple-darwin ;;
  source) target=x86_64-unknown-linux-gnu ;;
  *) echo "Unsupported platform: $platform" >&2; exit 1 ;;
esac
test "$(rustc -vV | sed -n 's/^host: //p')" = "$target"
export RUSTC_WRAPPER=""
export RUSTFLAGS="-Ctarget-feature=-crt-static --remap-path-prefix=$workspace=/build/libsignal"
export MACOSX_DEPLOYMENT_TARGET=15.0

if [[ $platform == source ]]; then
  bundle="$workspace/libsignal-$version-source"
  mkdir -p "$bundle"
  source_git archive "$revision" | tar -x -C "$bundle"
  cp -R "$publisher/packaging" "$bundle/publisher"
  cp "$publisher/.github/workflows/libsignal-ffi.yml" "$bundle/publisher/workflow.yml"
  cd "$bundle"
  # Copy complete packages for the FFI library and its build dependencies
  # across all supported targets; keep the original Cargo.lock for normal builds.
  for ffi_target in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu aarch64-apple-darwin; do
    cargo tree --locked -p libsignal-ffi --target "$ffi_target" --edges normal,build --prefix none --format '{p}' > "$workspace/tree-$ffi_target"
  done
  cargo vendor --locked --versioned-dirs "$workspace/vendor" >/dev/null
  python3 "$publisher/packaging/bundle-dependencies.py" "$workspace" "$bundle"
  # Include the pinned toolchain's standard library sources and license notices.
  rustup component add rust-src
  sysroot=$(rustc --print sysroot)
  mkdir -p rust-toolchain-source
  cp -R "$sysroot/lib/rustlib/src/rust/library" rust-toolchain-source/
  cp "$sysroot"/share/doc/rust/COPYRIGHT*.html rust-toolchain-source/
  cp -R "$sysroot/share/doc/rust/licenses" rust-toolchain-source/
  tar --zstd -cf "$dist/libsignal-$version-source.tar.zst" -C "$workspace" "libsignal-$version-source"
  cp LICENSE "$dist/LICENSE-AGPL-3.0.txt"
else
  cargo build --locked --release -p libsignal-ffi
  archive="$upstream/target/release/libsignal_ffi.a"
  native_flags=(-ldl -lm -lz -pthread)
  if [[ $platform == darwin-arm64 ]]; then
    native_flags+=(-lc++ -framework Security -framework CoreFoundation -framework SystemConfiguration)
  else
    native_flags+=(-lstdc++)
  fi
  cc -std=c11 -I swift/Sources/SignalFfi "$publisher/packaging/smoke.c" "$archive" "${native_flags[@]}" -o "$workspace/smoke"
  "$workspace/smoke"

  python3 - "$archive" "$dist/libsignal_ffi-$version-$platform.zip" <<'PY'
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo
from shutil import copyfileobj

with ZipFile(sys.argv[2], "w", compression=ZIP_DEFLATED) as output:
    entry = ZipInfo("libsignal_ffi.a")
    entry.compress_type = ZIP_DEFLATED
    entry.external_attr = 0o100644 << 16
    with Path(sys.argv[1]).open("rb") as source, output.open(entry, "w") as dest:
        copyfileobj(source, dest)
PY
fi

cd "$dist"
if [[ $platform == source ]]; then
  sha256sum "libsignal-$version-source.tar.zst" LICENSE-AGPL-3.0.txt > source.sha256
else
  if [[ $platform == darwin-arm64 ]]; then
    shasum -a 256 "libsignal_ffi-$version-$platform.zip" > "$platform.sha256"
  else
    sha256sum "libsignal_ffi-$version-$platform.zip" > "$platform.sha256"
  fi
fi
