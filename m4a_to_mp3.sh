#!/usr/bin/env bash

set -euo pipefail

IN_FN="$1"
if [[ "$#" < 2 ]]; then
    OUT_FN="${IN_FN%.*}.mp3"
else
    OUT_FN="$2"
fi

echo
echo "IN_FN:  ${IN_FN}"
echo "OUT_FN: ${OUT_FN}"

if [[ "$IN_FN" == "$OUT_FN" ]]; then
    echo >&2
    echo "\$OUT_FN cannot be == \$IN_FN: ${IN_FN}" >&2
    exit 2
fi

ffmpeg -i "$IN_FN" -c:a libmp3lame -q:a 2 "$OUT_FN"
