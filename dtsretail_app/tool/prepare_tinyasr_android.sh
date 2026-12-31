#!/usr/bin/env bash
# Build an optional arm64 Android recognizer; ordinary Flutter builds need none of this.
set -euo pipefail
app="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ndk="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
if [[ -z "$ndk" ]]; then
  echo "Set ANDROID_NDK_HOME to an installed Android NDK r28+ directory." >&2
  exit 1
fi
case "$(uname -s)" in
  Linux) host=linux-x86_64 ;;
  Darwin) host=darwin-x86_64 ;;
  *) echo "Use Linux or macOS (or WSL with a Linux NDK)." >&2; exit 1 ;;
esac
clang="$ndk/toolchains/llvm/prebuilt/$host/bin/aarch64-linux-android21-clang++"
if [[ ! -x "$clang" ]]; then echo "Missing NDK compiler: $clang" >&2; exit 1; fi
for command in git curl gzip rustup; do command -v "$command" >/dev/null || { echo "Missing $command" >&2; exit 1; }; done
if command -v sha256sum >/dev/null; then
  check_sha() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
else
  check_sha() { printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -; }
fi
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
engine=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
# Model payloads are content-pinned by the publisher's exact SHA-256 values.
# Use the currently Apache-licensed release, not the older GPL license snapshot.
model_base=https://huggingface.co/TelegramMessenger/TinyASR/resolve/main
download() { curl --fail --location --proto '=https' --retry 3 --connect-timeout 20 --max-time 600 "$1" -o "$2"; }
git init -q "$work/engine"
git -C "$work/engine" remote add origin https://github.com/dkaraush/tinyasr.git
git -C "$work/engine" fetch --depth=1 origin "$engine"
git -C "$work/engine" checkout -q --detach FETCH_HEAD
[[ "$(git -C "$work/engine" rev-parse HEAD)" == "$engine" ]]
download "$model_base/models/en-es-it-pt.tzf.gz" "$work/model.gz"
check_sha 7f2dcfcf16abd076769291aff538afa48ae08697c1ec69b90c7b9896f28b2e20 "$work/model.gz"
download "$model_base/models/silero_vad.onnx.gz" "$work/vad.gz"
check_sha 4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13 "$work/vad.gz"
download "$model_base/LICENSE" "$work/model-license.txt"
grep -q 'Apache License' "$work/model-license.txt" || { echo "Model license changed; review before packaging." >&2; exit 1; }
# Refuse a fallback to the original GPL distribution.
if grep -q 'GNU GENERAL PUBLIC LICENSE' "$work/model-license.txt"; then
  echo "Unexpected model license; review before packaging." >&2; exit 1
fi
download 'https://raw.githubusercontent.com/snakers4/silero-vad/446da2ad95fc90d67a3b12e12ea3f5410b9b3ec4/LICENSE' "$work/vad-license.txt"
grep -q 'MIT License' "$work/vad-license.txt"
gzip -dc "$work/model.gz" > "$work/model.tzf"
gzip -dc "$work/vad.gz" > "$work/silero_vad.onnx"
rust=1.92.0
rustup toolchain install "$rust" --profile minimal
rustup target add --toolchain "$rust" aarch64-linux-android
(
  cd "$work/engine"
  export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$clang"
  cargo "+$rust" build --release --target aarch64-linux-android --features c-api
)
"$clang" -std=c++17 -O2 -fPIC -shared -static-libstdc++ \
  -Wl,--no-undefined -Wl,-z,max-page-size=16384 \
  -I"$work/engine/include" "$app/android/app/src/main/cpp/tinyasr_jni.cpp" \
  "$work/engine/target/aarch64-linux-android/release/libtinyasr.a" \
  -llog -ldl -lm -o "$work/libtinyasr_bnext.so"
# Publish only when all checks and the native link succeeded.
assets="$app/android/app/src/main/assets/tinyasr"
libs="$app/android/app/src/main/jniLibs/arm64-v8a"
mkdir -p "$assets" "$libs"
cp "$work/model.tzf" "$work/silero_vad.onnx" "$assets/"
cp "$work/engine/LICENSE" "$assets/TinyASR-engine-LICENSE.txt"
cp "$work/model-license.txt" "$assets/TinyASR-model-LICENSE.txt"
cp "$work/vad-license.txt" "$assets/Silero-VAD-LICENSE.txt"
cp "$work/libtinyasr_bnext.so" "$libs/"
echo "Ready. Run flutter run --dart-define=BNEXT_TINYASR=true on arm64 Android."
