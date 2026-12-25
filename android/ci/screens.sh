#!/bin/bash
# Starts an Android emulator and walks through the app's screens.
set -euo pipefail
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
image="system-images;android-35;google_apis;x86_64"
sudo chmod 666 /dev/kvm
yes | "$tools/sdkmanager" --licenses > /dev/null || true
"$tools/sdkmanager" --install "$image" emulator platform-tools > /dev/null
echo no | "$tools/avdmanager" create avd --force --name phone --package "$image" --device pixel_6
adb="$ANDROID_HOME/platform-tools/adb"
"$ANDROID_HOME/emulator/emulator" -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect > emulator.log 2>&1 &
trap '"$adb" emu kill || true' EXIT
timeout 300 "$adb" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done'
gradle --console=plain :app:connectedDebugAndroidTest
