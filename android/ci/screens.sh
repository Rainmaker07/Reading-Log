#!/bin/bash
# Starts an Android emulator and walks through the app's screens.
set -euo pipefail
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
image="system-images;android-35;google_apis;x86_64"
# Both tools have to look for the phone in the same place.
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
sudo chmod 666 /dev/kvm
yes | "$tools/sdkmanager" --licenses > /dev/null || true
"$tools/sdkmanager" --install "$image" emulator platform-tools > /dev/null
echo no | "$tools/avdmanager" create avd --force --name phone --package "$image" --device pixel_6
adb="$ANDROID_HOME/platform-tools/adb"
"$ANDROID_HOME/emulator/emulator" -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect > emulator.log 2>&1 &
phone=$!
trap 'tail -40 emulator.log; kill $phone 2> /dev/null || true' EXIT
# Compile while the phone starts.
gradle --console=plain :app:assembleDebug :app:assembleDebugAndroidTest :app:assembleRelease
for _ in $(seq 150); do
  kill -0 $phone || { echo "::error::The emulator stopped"; exit 1; }
  [ "$("$adb" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ] && break
  sleep 2
done
"$adb" shell getprop ro.build.version.release
gradle --console=plain :app:connectedDebugAndroidTest

# The version people install is shrunk, which can break it, so see that it starts too.
app=com.rainmaker07.readinglog
"$adb" install -r app/build/outputs/apk/release/app-release.apk
"$adb" logcat -c
"$adb" shell am start -W -n "$app/$app.ui.MainActivity"
sleep 5
mkdir -p app/build/reports
"$adb" exec-out screencap -p > app/build/reports/installed.png
"$adb" shell pidof "$app" || { "$adb" logcat -d -b crash; echo "::error::The installed app closed itself"; exit 1; }
