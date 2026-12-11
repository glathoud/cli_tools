# -*- coding: utf-8 -*-

# Text-to-speech in Georgian
# tts_ge.sh <out_filename> <in_phrase> [--slow]
#
# Install:
#
# sudo apt install python3-full
# python3 -m venv ~/.venvs/tts
# ~/.venvs/tts/bin/python3 -m pip install edge-tts
#
# Use at your own risk.
# Distributed under the Boost License, see file ./LICENSE

set -euo pipefail

FN="$1"
PHRASE="$2"
SLOW_PY_PART=""
if [[ 2 < $# ]]; then
    if [[ "--slow" == "$3" ]]; then
        SLOW_PY_PART=", rate='-50%'"
    else
        echo "Unknown option $3" >&2
        exit 1
    fi
fi

#VOICE="ka-GE-EkaNeural"    # female
VOICE="ka-GE-GiorgiNeural"  # male

~/.venvs/tts/bin/python3 -c "import edge_tts; edge_tts.Communicate('${PHRASE}', '${VOICE}'${SLOW_PY_PART}).save_sync('${FN}')"
