#!/usr/bin/env bash
# Browses with Calm, then looks for any trace of it on the Mac. Usage: check-nothing-left.sh <Calm.app>
set -euo pipefail

[ $# -eq 1 ] || { echo "usage: check-nothing-left.sh <Calm.app>" >&2; exit 2; }
marker=calm-marker-7391
id=io.github.bakedtoken.browser

"$1/Contents/MacOS/Calm" --visit "https://example.com/?$marker"
# Some things are written a moment after an app quits.
sleep 5

places=("$TMPDIR" "$(getconf DARWIN_USER_CACHE_DIR)")
own=()
for folder in WebKit Caches HTTPStorages Cookies "Application Support" "Saved Application State" Preferences Containers; do
  for path in "$HOME/Library/$folder/$id"*; do
    if [ -e "$path" ]; then own+=("$path"); fi
  done
done
places+=(${own[@]+"${own[@]}"})
printf 'Looking in: %s\n' "${places[@]}"

found=$({
  find "${places[@]}" -name "*$marker*" 2> /dev/null || true
  grep -rlaF "$marker" "${places[@]}" 2> /dev/null || true
  # The names of the sites visited are looked for only in Calm's own folders, where only Calm could have put them.
  if [ ${#own[@]} -gt 0 ]; then grep -rlaF -e example.com -e duckduckgo.com "${own[@]}" 2> /dev/null || true; fi
} | sort -u)

if [ -n "$found" ]; then
  echo "LEFT BEHIND:"
  echo "$found"
  exit 1
fi
echo "NOTHING LEFT"
