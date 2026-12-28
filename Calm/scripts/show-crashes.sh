#!/usr/bin/env bash
# Prints where the tests or the app crashed, so it can be read in GitHub's log.
sleep 5
for report in ~/Library/Logs/DiagnosticReports/{xctest,Calm}*.ips; do
  [ -e "$report" ] || continue
  python3 - "$report" <<'PY'
import json, sys
text = open(sys.argv[1]).read().split("\n", 1)
report = json.loads(text[1])
print(json.loads(text[0]).get("app_name"), report.get("exception"), report.get("asi"))
images = report.get("usedImages", [])
for frame in report["threads"][report.get("faultingThread", 0)]["frames"][:40]:
    print("  ", images[frame["imageIndex"]].get("name"), frame.get("symbol"), frame.get("sourceFile", ""), frame.get("sourceLine", ""))
PY
done
