#!/bin/sh
# Regenerates expected.txt from the original JavaScript with headless Edge.
# Pass a fight number to print that fight step by step instead.
here=$(cd "$(dirname "$0")" && pwd)
url="file:///$(cygpath -m "$here")/trace.html"
[ -n "$1" ] && url="$url?fight=$1"
"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" --headless --disable-gpu --allow-file-access-from-files \
  --user-data-dir="$(cygpath -w "$(mktemp -d)")" --virtual-time-budget=600000 --dump-dom "$url" 2>/dev/null |
  tr -d '\r' | sed -n '/BEGIN$/,/^END/p' | sed '1d;$d' | sed 's/&gt;/>/g;s/&lt;/</g;s/&amp;/\&/g'
