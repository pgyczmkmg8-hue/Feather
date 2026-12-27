#!/bin/sh
# Keep the latest Feather IPA in iCloud Drive (Entertainment/Tech/ipa file/Output), one file only:
# the new version is copied and checked first, then older Feather_<version>.ipa files are deleted.
# Other apps' files in that folder are never touched.
#
# Usage: sh tools/export-ipa.sh <version> [ipa]
set -e
VERSION=${1:?version}
IPA=${2:-packages/Feather.ipa}
OUTPUT=${FEATHER_OUTPUT:-"$HOME/Library/Mobile Documents/com~apple~CloudDocs/Entertainment/Tech/ipa file/Output"}

if [ ! -d "$(dirname "$OUTPUT")" ]; then
	echo "No iCloud folder on this Mac, skipping: $OUTPUT"
	exit 0
fi
mkdir -p "$OUTPUT"

NEW="$OUTPUT/Feather_$VERSION.ipa"
cp "$IPA" "$NEW"
cmp -s "$IPA" "$NEW" || { echo "The copy differs from $IPA, old versions kept" >&2; exit 1; }

for OLD in "$OUTPUT"/Feather_[0-9]*.ipa; do
	[ "$OLD" = "$NEW" ] || [ ! -f "$OLD" ] || rm "$OLD"
done
echo "Exported $NEW"
