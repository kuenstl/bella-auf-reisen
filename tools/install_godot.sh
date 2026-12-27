#!/bin/sh
# Installs Godot and its Android and web export templates, with fixed checksums.
# Usage: tools/install_godot.sh <folder>   -> <folder>/godot
set -e
VERSION=4.7.2
DIR=$1
TEMPLATES="$HOME/.local/share/godot/export_templates/$VERSION.stable"
URL="https://github.com/godotengine/godot/releases/download/$VERSION-stable"
[ -x "$DIR/godot" ] && [ -f "$TEMPLATES/android_release.apk" ] && [ -f "$TEMPLATES/web_nothreads_release.zip" ] && { echo "Godot $VERSION is already installed"; exit 0; }
mkdir -p "$DIR" "$TEMPLATES"
curl -sSfL --retry 3 -o "$DIR/godot.zip" "$URL/Godot_v$VERSION-stable_linux.x86_64.zip" &
FIRST=$!
curl -sSfL --retry 3 -o "$DIR/templates.tpz" "$URL/Godot_v$VERSION-stable_export_templates.tpz"
wait $FIRST
sha512sum -c <<SUMS
9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65  $DIR/godot.zip
ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079  $DIR/templates.tpz
SUMS
unzip -qo "$DIR/godot.zip" -d "$DIR"
mv "$DIR/Godot_v$VERSION-stable_linux.x86_64" "$DIR/godot"
unzip -qoj "$DIR/templates.tpz" templates/android_release.apk templates/android_debug.apk templates/web_nothreads_release.zip templates/version.txt -d "$TEMPLATES"
rm "$DIR/godot.zip" "$DIR/templates.tpz"
"$DIR/godot" --version
