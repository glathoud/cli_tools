#!/usr/bin/env bash

# Call naiveproxy without having to write a config.json file
#
# First need to put naiveproxy's "naive" in the PATH
#
# Provided under the Boost License, see file ./LICENSE
# Use at your own risk.

pkill naive

set -euo pipefail

PROXY_URL="$1" # including basic_auth in the URL when relevant

CONF=$(mktemp /tmp/naiveproxy_wrap.XXXXXX.json)

echo
echo "temp file CONF: $CONF"

trap 'rm -f "$CONF"' EXIT

cat > "$CONF" <<EOF
{
  "listen": ["socks://127.0.0.1:1080", "http://127.0.0.1:8080"],
  "proxy": "${PROXY_URL}",
  "log": ""
}
EOF

# only to debug (may contain basic_auth info, so better not print)
#echo
#cat "$CONF"

# Instead of just:
#
#naive "${CONF}"
#
# we make sure that killing will actually kill the "naive" process
# (and also make sure to remove the temporary conf file)

exec {myfd}< "$CONF"
echo "myfd: $myfd"
rm -f "$CONF"
exec $(which naive) --config /dev/fd/${myfd}
