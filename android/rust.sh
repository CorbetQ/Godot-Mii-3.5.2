#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../native"
ndk=${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/27.3.13750724}
bin=$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$bin/aarch64-linux-android26-clang"
export CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER="$bin/armv7a-linux-androideabi26-clang"
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$bin/x86_64-linux-android26-clang"
export RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384"
build(){
    cargo build --locked --release --target "$1"
    mkdir -p "../android/build/rust/$2"
    cp "${CARGO_TARGET_DIR:-target}/$1/release/libplaza.so" "../android/build/rust/$2/"
}
build x86_64-linux-android x86_64
build aarch64-linux-android arm64-v8a
build armv7-linux-androideabi armeabi-v7a
