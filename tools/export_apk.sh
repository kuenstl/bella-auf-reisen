#!/bin/sh
# Builds the signed APK. Needs GODOT, ANDROID_HOME, JAVA_HOME and BELLA_KEYS (folder with keystore and password.txt).
set -e
cd "$(dirname "$0")/.."
SETTINGS="$HOME/.config/godot/editor_settings-4.7.tres"
mkdir -p build "$(dirname "$SETTINGS")"
[ -f "$SETTINGS" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$SETTINGS"
sed -i '/^export\/android\/\(java\|android\)_sdk_path/d' "$SETTINGS"
printf 'export/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\n' "$JAVA_HOME" "$ANDROID_HOME" >> "$SETTINGS"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$BELLA_KEYS/bella-release.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=bella
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(cat "$BELLA_KEYS/password.txt")
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD

# Android only lets an app speak if its manifest asks for the text-to-speech service.
MANIFEST=android/build/src/main/AndroidManifest.xml
if [ ! -f "$MANIFEST" ]; then
	mkdir -p android/build
	unzip -qo "$HOME/.local/share/godot/export_templates/4.7.2.stable/android_source.zip" -d android/build
	touch android/build/.gdignore
	printf '4.7.2.stable' > android/.build_version
fi
grep -q TTS_SERVICE "$MANIFEST" || sed -i 's|^</manifest>|    <queries><intent><action android:name="android.intent.action.TTS_SERVICE" /></intent></queries>\n</manifest>|' "$MANIFEST"
"$GODOT" --headless --path . --export-release Android build/bella.apk
