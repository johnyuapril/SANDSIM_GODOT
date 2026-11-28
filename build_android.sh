#!/bin/sh
# 안드로이드용 라이브러리 빌드 (리눅스·맥). 필요: scons, ANDROID_HOME(안에 ndk/28.1.13356709) 또는 ANDROID_NDK_ROOT
set -e
cd "$(dirname "$0")"
for a in arm64 x86_64; do for t in template_debug template_release; do scons platform=android arch=$a target=$t -j8; done; done
ls project/bin/*android*
