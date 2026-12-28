#!/usr/bin/env bash
# Builds the FFmpeg audio decoders (LGPL 2.1 or later) together with the Media3 JNI bridge
# into libffmpegJNI.so for armeabi-v7a and arm64-v8a. Runs in Git Bash on Windows and on Linux.
#
#   ./build.sh [work directory]     (default: ./build)
#
# Requires the Android NDK (see README.md). Set NDK=/path/to/ndk to choose one.
# To build other decoders: DECODERS="flac mp3 opus" ./build.sh
set -euo pipefail

FFMPEG_COMMIT=573f2b81ebd97da81def2ba762e81b0328547004   # branch release/6.0, unmodified, see source/
DECODERS=${DECODERS:-"ac3 flac mp2 mp3 opus vorbis"}
API=24                                                    # minSdk

ROOT=$(cd "$(dirname "$0")" && { pwd -W 2>/dev/null || pwd; })
MODULE=$ROOT/decoder-ffmpeg/src/main
WORK=${1:-$ROOT/build}
case "$(uname -s)" in
  Linux) HOST=linux-x86_64; EXE=; SDK=${ANDROID_HOME:-$HOME/Android/Sdk} ;;
  *) HOST=windows-x86_64; EXE=.exe; SDK=$(cygpath -m "${ANDROID_HOME:-$LOCALAPPDATA/Android/Sdk}") ;;
esac
NDK=${NDK:-$(ls -d "$SDK"/ndk/* | sort -V | tail -1)}
BIN=$NDK/toolchains/llvm/prebuilt/$HOST/bin
MAKE=$NDK/prebuilt/$HOST/bin/make$EXE
echo "NDK: $NDK"

mkdir -p "$WORK/tmp"; WORK=$(cd "$WORK" && { pwd -W 2>/dev/null || pwd; })
export TMPDIR=$WORK/tmp
SRC=$WORK/src
if [ ! -f "$SRC/configure" ]; then
  (cd "$ROOT/source" && sha256sum -c SHA256SUMS)
  mkdir -p "$SRC"
  # The archive is passed on stdin: GNU tar would take the colon in C:/ for a host name
  xz -dc "$ROOT/source/ffmpeg-573f2b81ebd9.tar.xz" | tar -xf - -C "$SRC" --strip-components=1
fi

build() { # ABI, clang target, configure options
  local abi=$1 target=$2; shift 2
  local out=$WORK/$abi
  local stamp="$FFMPEG_COMMIT $NDK $DECODERS"
  mkdir -p "$out"; cd "$out"
  if [ "$(cat done.stamp 2>/dev/null || true)" != "$stamp" ]; then
  cd "$WORK"; rm -rf "$out"; mkdir -p "$out"; cd "$out"
  "$SRC/configure" --prefix="$out/install" --target-os=android --enable-cross-compile "$@" \
    --cc="$BIN/clang$EXE --target=$target$API" --cxx="$BIN/clang++$EXE --target=$target$API" \
    --ld="$BIN/clang$EXE --target=$target$API" \
    --nm="$BIN/llvm-nm$EXE" --ar="$BIN/llvm-ar$EXE" --ranlib="$BIN/llvm-ranlib$EXE" --strip="$BIN/llvm-strip$EXE" \
    --enable-static --disable-shared --enable-pic --disable-everything --disable-programs --disable-doc \
    --disable-avdevice --disable-avformat --disable-swscale --disable-postproc --disable-avfilter \
    --enable-swresample --disable-symver --disable-v4l2-m2m --disable-vulkan --disable-autodetect --disable-debug \
    $(printf -- '--enable-decoder=%s ' $DECODERS)
  grep -q '^#define FFMPEG_LICENSE "LGPL version 2.1 or later"' config.h || { echo "Unexpected license"; exit 1; }
  # configure writes paths in Git Bash format (/c/...), which make for Windows does not understand
  local unix; unix=$(cd "$SRC" && pwd)
  sed -i "s#$unix#../src#g" Makefile ffbuild/config.mak
  "$MAKE" -j4 SHELL=sh
  echo "$stamp" > done.stamp
  fi
  local dest=$MODULE/jniLibs/$abi; mkdir -p "$dest"
  # 16 KB pages, required for devices with Android 15 or later
  "$BIN/clang++$EXE" --target=$target$API -shared -fPIC -O2 -std=c++17 -fvisibility=hidden -fvisibility-inlines-hidden \
    -I"$SRC" -I"$out" "$MODULE/jni/ffmpeg_jni.cc" -o "$dest/libffmpegJNI.so" \
    libswresample/libswresample.a libavcodec/libavcodec.a libavutil/libavutil.a \
    -static-libstdc++ -Wl,-Bsymbolic -Wl,--exclude-libs,ALL -Wl,--gc-sections -Wl,--no-undefined -Wl,-z,max-page-size=16384 -llog -landroid -lm -s
  echo "$abi: $(wc -c < "$dest/libffmpegJNI.so") bytes"
}

build armeabi-v7a armv7a-linux-androideabi --arch=arm --cpu=armv7-a --extra-cflags="-march=armv7-a -mfloat-abi=softfp" > "$WORK/armeabi-v7a.log" 2>&1 & A=$!
build arm64-v8a aarch64-linux-android --arch=aarch64 --cpu=armv8-a > "$WORK/arm64-v8a.log" 2>&1 & B=$!
OK=0
wait $A || OK=1
wait $B || OK=1
for abi in armeabi-v7a arm64-v8a; do echo "== $abi"; tail -n 5 "$WORK/$abi.log"; done
exit $OK
