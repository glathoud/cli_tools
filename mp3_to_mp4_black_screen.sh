#!/usr/bin/env bash

set -euo pipefail

IN_FN="$1"
if [[ "$#" < 2 ]]; then
    OUT_FN="${IN_FN%.*}.mp4"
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

ffmpeg -f lavfi -i color=c=black:s=1920x1080:r=25 -i "$IN_FN" -c:v libx264 -tune stillimage -c:a aac -b:a 192k -pix_fmt yuv420p -shortest "$OUT_FN"
