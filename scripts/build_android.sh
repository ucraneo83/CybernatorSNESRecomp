#!/usr/bin/env bash
# Build the Android APK in WSL. Needs a ticket (~10 min) and the NDK in ~/android/ndk.
#
#   bash scripts/build_android.sh [OUT_DIR]        default ~/cyb-release/out
#
# Interpreter only and built from a clean clone of the last commit, like build_release.sh. KEEP=1 brings the clone of
# the last run up to date instead and compiles only what changed. APK_SIGN is the program that signs the APK
# (IN.apk OUT.apk); the key itself is not this project's business and never enters the repository.
# ABI=x86_64 builds the same app for the Android emulator (scripts/test_android.sh): OUT_DIR/test-x86_64.apk, not for players.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
W="$HOME/cyb-release"; S="$W/src-android"; OUT="${1:-$W/out}"; ABI="${ABI:-arm64-v8a}"; B="build-android"; [ "$ABI" = arm64-v8a ] || B="$B-$ABI"; export STAGE="$W/stage-android"
SDL="$HOME/uns-roms/sdl3-src"
. "$HOME/android/env.sh"
NDK="${ANDROID_NDK:-$ANDROID_HOME/ndk/27.3.13750724}"
[ -f "$NDK/build/cmake/android.toolchain.cmake" ] || { echo "no NDK at $NDK" >&2; exit 1; }
[ -z "$(git -C "$ROOT" status --porcelain)" ] || { echo "commit first: built from the last commit" >&2; exit 1; }
BUILD_NUMBER="$(tr -d "[:space:]" < "$ROOT/BUILD")"; export BUILD_NUMBER     # one more for every release: Android refuses to go back

bash "$ROOT/scripts/framework.sh"
mkdir -p "$W" "$OUT"; rm -rf "$STAGE"
if [ "${KEEP:-0}" = 1 ]; then
  git -C "$S" pull -q --ff-only
else
  rm -rf "$S"
  git clone -q "$ROOT" "$S"
  ln -s "$(readlink -f "$ROOT/snesrecomp")" "$S/snesrecomp"
  ln -s "$(readlink -f "$ROOT/recomp-ui")" "$S/recomp-ui"
fi
[ "$(git -C "$S" rev-parse HEAD)" = "$(git -C "$ROOT" rev-parse HEAD)" ] || { echo "the clone is not at the last commit" >&2; exit 1; }
[ ! -e "$S/src/gen" ] || { echo "the clean clone has generated code" >&2; exit 1; }
cd "$S"
CRC="$(sed -n 's/^expected_crc32 *= *//p' rom_identity.txt | tr a-f A-F)"
grep -q "name=\"rom_crc\">$CRC<" android/app/src/main/res/values/values.xml || { echo "values.xml names another ROM than rom_identity.txt" >&2; exit 1; }
bash scripts/verify_rom_picker.sh

echo "== libmain.so ($ABI) =="
MAP="-ffile-prefix-map=$HOME=."
cmake -S . -B "$B" -G Ninja -DCMAKE_BUILD_TYPE=Release -DSNESRECOMP_INTERPRETER_ONLY=ON \
  "-DCMAKE_TOOLCHAIN_FILE=$NDK/build/cmake/android.toolchain.cmake" -DANDROID_ABI="$ABI" \
  -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_static -DRECOMP_PERSISTENCE_ZLIB=BUNDLED "-DFETCHCONTENT_SOURCE_DIR_SDL3=$SDL" \
  "-DCMAKE_C_FLAGS=$MAP" "-DCMAKE_CXX_FLAGS=$MAP" \
  "-DCMAKE_SHARED_LINKER_FLAGS=-Wl,-z,max-page-size=16384" > "$W/cfg-android.log" 2>&1 \
  || { tail -20 "$W/cfg-android.log"; exit 1; }
grep "INTERPRETER ONLY" "$W/cfg-android.log"
nice -n 15 ninja -C "$B" -j"${JOBS:-2}" CybernatorSNESRecomp > "$W/bld-android.log" 2>&1 \
  || { grep -E "error|FAILED" "$W/bld-android.log" | head -20; exit 1; }

echo "== APK =="
TOOLS="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
mkdir -p "$STAGE/java" "$STAGE/jni/$ABI" "$STAGE/assets/assets" "$STAGE/assets/licenses"
"$TOOLS/llvm-strip" -o "$STAGE/jni/$ABI/libmain.so" "$B/libmain.so"
"$TOOLS/llvm-nm" -D --defined-only "$STAGE/jni/$ABI/libmain.so" > "$W/symbols-android.txt"
for f in SDL_main JNI_OnLoad Java_recomp_host_GameActivity_nativeState Java_recomp_host_GameActivity_nativeButtons; do
  grep -q " $f\$" "$W/symbols-android.txt" || { echo "libmain.so lacks $f" >&2; exit 1; }
done
cp -r "$SDL/android-project/app/src/main/java/org" "$STAGE/java/"
cp -r recomp-ui/assets/common/. recomp-ui/assets/consoles/snes/. "$STAGE/assets/assets/"
cp launcher_assets/theme_game.ini "$STAGE/assets/assets/"
cp launcher_assets/img/brand_game.tga launcher_assets/img/pad.tga "$STAGE/assets/assets/img/"     # pad.tga: without the console's lettering
rm -f "$STAGE/assets/assets/img/brand_mark.tga"                                                    # the console's logo
[ ! -d mods ] || cp -r mods "$STAGE/assets/"
cp LICENSE "$STAGE/assets/licenses/LICENSE.txt"
cp snesrecomp/LICENSE "$STAGE/assets/licenses/LICENSE-snesrecomp.txt"
cp snesrecomp/THIRD_PARTY_ATTRIBUTION.md "$STAGE/assets/licenses/THIRD_PARTY_ATTRIBUTION.txt"
cp recomp-ui/LICENSE "$STAGE/assets/licenses/LICENSE-recomp-ui.txt"
cp recomp-ui/licenses/* "$STAGE/assets/licenses/"      # the start window's fonts and flags; their NOTICE.md are in assets/
cp snesrecomp/external/shared-cores/recomp-persistence-core/third_party/zlib/LICENSE "$STAGE/assets/licenses/LICENSE-zlib.txt"
cp "$SDL/LICENSE.txt" "$STAGE/assets/licenses/LICENSE-SDL3.txt"
nice -n 15 gradle -p android --offline --console=plain :app:assembleRelease > "$W/apk.log" 2>&1 || { tail -30 "$W/apk.log"; exit 1; }
if [ "$ABI" != arm64-v8a ]; then       # signed with the throw-away key of the build tools
  cp android/app/build/outputs/apk/release/app-release.apk "$OUT/test-$ABI.apk"; ls -la "$OUT/test-$ABI.apk"; exit 0
fi
sh "${APK_SIGN:-$HOME/android/keys/sign.sh}" android/app/build/outputs/apk/release/app-release.apk "$OUT/Cybernator-Android.apk"
"$ANDROID_HOME"/build-tools/34.0.0/apksigner verify "$OUT/Cybernator-Android.apk"
"$ANDROID_HOME"/build-tools/34.0.0/zipalign -c -P 16 4 "$OUT/Cybernator-Android.apk" 2>/dev/null \
  || "$ANDROID_HOME"/build-tools/34.0.0/zipalign -c -p 4 "$OUT/Cybernator-Android.apk"
"$ANDROID_HOME"/build-tools/34.0.0/aapt2 dump badging "$OUT/Cybernator-Android.apk" > "$W/badging.txt"
grep -E "^(package|sdkVersion|targetSdkVersion|uses-permission|application-label:|native-code)" "$W/badging.txt"

echo "== check: no ROM bytes, no user name =="
python3 -I tools/check_apk.py "$OUT/Cybernator-Android.apk"
CRC="$(python3 -I -c 'import sys,zlib;print("%08X"%zlib.crc32(open(sys.argv[1],"rb").read()))' "$OUT/Cybernator-Android.apk")"
sed "s/@BUILD@/$BUILD_NUMBER/; s/@DATE@/$(date +%F)/; s/@CRC@/$CRC/" docs/README-ANDROID.txt > "$OUT/Cybernator-Android-README.txt"
