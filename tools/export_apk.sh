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
"$GODOT" --headless --path . --export-release Android build/unpatched.apk

# Add the text-to-speech declaration, then align and sign again.
TOOLS=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
python3 tools/patch_manifest.py build/unpatched.apk build/unaligned.apk
"$TOOLS/zipalign" -f -P 16 4 build/unaligned.apk build/bella.apk
"$TOOLS/apksigner" sign --ks "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" --ks-key-alias bella \
	--ks-pass env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD build/bella.apk
rm -f build/unpatched.apk* build/unaligned.apk build/bella.apk.idsig
"$TOOLS/aapt2" dump xmltree --file AndroidManifest.xml build/bella.apk 2>/dev/null | grep -q TTS_SERVICE
echo "build/bella.apk ready"
