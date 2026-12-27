#!/bin/sh
# Checks a finished APK: signature, permissions, speech access, contents and size.
# Usage: ANDROID_HOME=... tools/verify_apk.sh build/bella.apk
APK=$1
CERT=56879770dcd085235caa909d98826adafd69eb9e9794c768d2fb58c280ab4701
TOOLS=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
failed=0
fail() { echo "FAIL: $1"; failed=1; }

[ -f "$APK" ] || { echo "FAIL: $APK does not exist"; exit 1; }
"$TOOLS/apksigner" verify --print-certs "$APK" 2>/dev/null | grep -q "SHA-256 digest: $CERT" || fail "not signed with Bella's key, so it would not install as an update"
"$TOOLS/zipalign" -c -P 16 4 "$APK" > /dev/null || fail "not aligned"
badging=$("$TOOLS/aapt2" dump badging "$APK" 2>/dev/null)
echo "$badging" | grep -q "^package: name='at.bellareise.game'" || fail "wrong package name"
echo "$badging" | grep "uses-permission" && fail "the game must not ask for any permission"
"$TOOLS/aapt2" dump xmltree --file AndroidManifest.xml "$APK" 2>/dev/null | grep -q TTS_SERVICE || fail "speech declaration missing"
files=$(unzip -l "$APK") || fail "archive is damaged"
echo "$files" | grep -E "assets/(tests|tools|art_raw|private_photos)/|keystore|password" && fail "contains files that do not belong in the game"
echo "$files" | grep -q "assets/content/wien.json" || fail "content missing"
[ "$(wc -c < "$APK")" -lt 150000000 ] || fail "larger than 150 MB"
[ $failed = 0 ] && echo "APK ok: $(echo "$badging" | sed -n "s/.*versionCode='\([0-9]*\)' versionName='\([^']*\)'.*/version \2 (\1)/p")"
exit $failed
