#!/usr/bin/env bash
# Prints a picture into GitHub's log as text, so it can be looked at. Usage: print-picture.sh <png> <name>
set -euo pipefail
small=$(mktemp -d)/picture.jpg
sips -Z 1400 -s format jpeg -s formatOptions 60 "$1" --out "$small" > /dev/null
echo "PICTURE BEGIN $2"
base64 -i "$small" | fold -w 200
echo
echo "PICTURE END $2"
