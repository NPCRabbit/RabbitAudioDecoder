# FFmpeg audio decoder for Media3 (source and build script)

Corresponding source for the FFmpeg audio decoder library `libffmpegJNI.so` that ships with the Android TV app
**Rabbit Media Player**. The app itself is not part of this repository.

This software uses libraries from the [FFmpeg](https://ffmpeg.org) project under the
[LGPL version 2.1 or later](licenses/LGPL-2.1.txt).

## Contents

| Path | What | License |
|---|---|---|
| `source/` | FFmpeg, complete and unmodified: branch `release/6.0`, commit `573f2b81ebd97da81def2ba762e81b0328547004` | LGPL 2.1 or later (the parts used here) |
| `decoder-ffmpeg/src/main/java`, `.../jni` | Media3 FFmpeg extension, from [androidx/media](https://github.com/androidx/media) 1.11.1 (`libraries/decoder_ffmpeg`) | [Apache 2.0](licenses/Apache-2.0.txt) |
| `decoder-ffmpeg/src/main/jniLibs` | The compiled library as shipped in the app | FFmpeg: LGPL 2.1 or later, JNI bridge: Apache 2.0 |
| `build.sh` | Script that builds the library, including all `configure` options | Apache 2.0 |

Included decoders: AC-3, FLAC, MP2, MP3, Opus, Vorbis. FFmpeg is configured without `--enable-gpl` and
`--enable-nonfree`; the script stops if the resulting license is not "LGPL version 2.1 or later".

**Changes to the Media3 extension:** MP2 (`audio/mpeg-L2`) uses the `mp2` decoder instead of `mp3`
(`FfmpegLibrary.java`), and the experimental video renderer is left out. FFmpeg itself is not changed.

## Building

With this NDK version the result is byte-identical to the shipped library.

Requirements: Android NDK 30.0.16248370 (SDK Manager), `bash`, `tar`, `xz` and `sha256sum`; Git Bash on Windows or Linux.

```bash
./build.sh
```

The script unpacks FFmpeg from `source/`, builds both ABIs and writes the result to `decoder-ffmpeg/src/main/jniLibs`.

## Using a modified version

The app loads `libffmpegJNI.so` as a separate shared library. To use your own version, change the FFmpeg source in
`build/src`, delete `build/*/done.stamp`, run `./build.sh` again and replace `lib/<abi>/libffmpegJNI.so` in the APK.
The APK then has to be signed again with your own key.
