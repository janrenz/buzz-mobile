#!/usr/bin/env bash
# Puts the TinyASR recognizer and its models into the next Android build, so the composer can
# dictate on the device. Build afterwards with --dart-define=BUZZ_ANDROID_DICTATION=true.
#
# Needs Rust with the aarch64-linux-android target and the Android NDK. Adds about 65 MB to the APK
# and works on arm64 phones. The source is pinned to a commit and the models to their SHA-256.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
crate="$root/android/tinyasr"
main="$root/android/app/src/main"
revision="c2e03f26442ab2e4b9e14c3919a85eede2f86d84"
min_sdk=29

source="$crate/vendor/tinyasr"
if [[ "$(git -C "$source" rev-parse HEAD 2>/dev/null)" != "$revision" ]]; then
    rm -rf "$source"
    git init -q "$source"
    git -C "$source" remote add origin https://github.com/dkaraush/tinyasr
    git -C "$source" sparse-checkout set --no-cone /src/ /Cargo.toml /LICENSE
    git -C "$source" fetch -q --depth 1 --filter=blob:none origin "$revision"
    git -C "$source" checkout -q FETCH_HEAD
fi

sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
ndk="${ANDROID_NDK_HOME:-$(find "$sdk/ndk" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -V | tail -n 1)}"
if [[ -z "$ndk" || ! -d "$ndk" ]]; then
    echo "error: no Android NDK found; set ANDROID_NDK_HOME" >&2
    exit 1
fi
bin="$(find "$ndk/toolchains/llvm/prebuilt" -mindepth 1 -maxdepth 1 -type d | head -n 1)/bin"

# 16 KB pages: required by Android 15 devices that use them.
CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$bin/aarch64-linux-android${min_sdk}-clang" \
CARGO_TARGET_AARCH64_LINUX_ANDROID_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384" \
    cargo build --release --locked --target aarch64-linux-android --manifest-path "$crate/Cargo.toml"
mkdir -p "$main/jniLibs/arm64-v8a"
cp "$crate/target/aarch64-linux-android/release/libbuzz_tinyasr.so" "$main/jniLibs/arm64-v8a/"

mkdir -p "$main/assets/tinyasr"
while read -r sha name; do
    target="$main/assets/tinyasr/$name"
    if [[ -f "$target" ]] && shasum -a 256 -c - <<<"$sha  $target" >/dev/null 2>&1; then
        continue
    fi
    curl -fsSL --retry 3 "https://github.com/dkaraush/tinyasr/raw/$revision/models/$name.gz" | gunzip >"$target.part"
    shasum -a 256 -c - <<<"$sha  $target.part" >/dev/null || {
        echo "error: checksum mismatch for $name" >&2
        exit 1
    }
    mv "$target.part" "$target"
done <<'MODELS'
93d31b5893148bc52012611ad0075fd84d1b51eee5b32bac8fca39fa1c8afdf3 en-es-it-pt.tzf
18d414e8063fc51930fde88790432d1072043f8a23962c494371471d3cdbb4dc fr-de.tzf
f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31 silero_vad.onnx
fd4535843d26625a3267b5ca269e145007c62188da718672930bb409653e64bc tinylid.bin
0a1d94dd4580a67ba3a38946ff66681e2640bf02e411604410a12b6103896ac9 tinypar.tpar
MODELS
echo "Dictation is in: build with --dart-define=BUZZ_ANDROID_DICTATION=true"
