#!/usr/bin/env bash

# Connect your computer through your phone's EveryProxy
# so as to benefit from any VPN running on your phone.
#
# Short example:
# ./everyproxy_singbox.sh 192.168.xxx.xxx
#
# Other usage: connect your twinfi hotspot to a local tunnel
# endpoint offered via socks5.
#
# Short example:
# ./everyproxy_singbox.sh 127.0.0.1
#
# Provided under the Boost License, see file ./LICENSE
# Use at your own risk.
#
# Note that by default, only a fixed list of applications are
# directed to it, so that background system connection noise stays
# on your local ISP network. You can edit that list of applications,
# see "process_name" further below.
#
# Alternatively, if you want the redirect to run system-wide, use
# the -a or --all option
#
#
# Requisites
#
# install sing-box from:
# https://sing-box.sagernet.org/installation/package-manager/#repository-installation
#
# Use:
# ./everyproxy_singbox.sh --all 192.168.<shown_by_everyproxy_SOCKS5>
# ./everyproxy_singbox.sh -a 192.168.<shown_by_everyproxy_SOCKS5>
# ./everyproxy_singbox.sh 192.168.<shown_by_everyproxy_SOCKS5>
#
# If you just do:
# ./everyproxy_singbox.sh
#
# then it tries to resolve the everyproxy IP from every-proxy.local
# but usually it is not a 192.168.*.* IP so that does not work.

set -euo pipefail

# 1. Parse arguments (-a / --all for unrestricted mode, plus optional IP)

ALL_TRAFFIC=""
PHONE_IP=""

for arg in "$@"; do
  case "$arg" in
    -a|--all)
      ALL_TRAFFIC=true
      ;;
    -h|--help)
      echo "Usage: $0 [-a|--all] [PHONE_IP]"
      echo "  -a, --all   Route ALL non-private system traffic (disable process_name whitelist)"
      exit 0
      ;;
    *)
      PHONE_IP="$arg"
      ;;
  esac
done

ALL_EXTRA_RULE_FOR_WSTUNNEL=''
FINAL="direct"
SOME_EXTRA_RULE=""
if [[ -n "${ALL_TRAFFIC}" ]]; then
    #ALL_EXTRA_RULE_FOR_WSTUNNEL=',{ "process_name": ["wstunnel"], "action": "route", "outbound": "direct" }'
    FINAL="everyproxy"
else
    SOME_EXTRA_RULE=$(cat <<EOF
      ,{
        "process_name": [
          "firefox", "firefox-bin", "chrome", "chromium", "brave",
          "qterminal", "bash", "zsh", "curl", "wget", "git", "ssh", "python3",
          "twinfi", "dnsmasq",
          "signal", "signal-desktop", "/opt/Signal/signal-desktop", "Telegram",
          "pip", "pipwire", "pipwire-pulse"
        ],
        "action": "route",
        "outbound": "everyproxy"
      }
EOF
                   )
fi

echo "ALL_TRAFFIC:   ${ALL_TRAFFIC}"
#if [[ -n "${ALL_EXTRA_RULE_FOR_WSTUNNEL}" ]]; then
#    echo "=> EXTRA RULE: ${ALL_EXTRA_RULE_FOR_WSTUNNEL}"
#fi

# 2. Prepare rule for twinfi, if present

TWINFI_SUBNET=""
if [ -x "$(command -v twinfi)" ]; then
    TWINFI_SUBNET=$( (twinfi status | grep -o -E 'Subnet [^ ,]+' | grep -o -E '[^ ,a-zA-Z]+') || echo "" )
fi
echo "TWINFI_SUBNET: $TWINFI_SUBNET"

TWINFI_RULE=""
if [[ -n "${TWINFI_SUBNET}" ]]; then
    TWINFI_RULE=$(cat <<EOF
    ,{ "source_ip_cidr": [ "${TWINFI_SUBNET}" ], "outbound": "everyproxy" }
EOF
              )
fi
echo "TWINFI_RULE: ${TWINFI_RULE}"

# 3. Resolve PHONE_IP (CLI arg -> mDNS ping -> fallback)

if [[ -z "$PHONE_IP" ]]; then
  PING_IP=$(ping -c1 -W1 every-proxy.local 2>/dev/null | head -1 | awk -F'[()]' '{print $2}' || true)
  if [[ "$PING_IP" == "192.168."* ]]; then
    PHONE_IP="$PING_IP"
  else
    PHONE_IP="192.168.0.100"
  fi
fi

echo "Using EveryProxy at ${PHONE_IP}:1080"

# 4. Generate temporary sing-box config in /run (RAM)
CONF=$(mktemp /tmp/everyproxy-singbox.XXXXXX.json)
trap 'rm -f "$CONF"' EXIT

cat > "$CONF" <<EOF
{
  "log": { "level": "info" },
  "inbounds": [
    {
      "type": "tun",
      "tag": "tun-in",
      "interface_name": "singtun0",
      "address": ["172.19.0.1/30"],
      "auto_route": true,
      "auto_redirect": true,
      "strict_route": true
    }
  ],
  "outbounds": [
    {
      "type": "socks",
      "tag": "everyproxy",
      "server": "${PHONE_IP}",
      "server_port": 1080
    },
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "dns": {
    "servers": [
      { "tag": "local-dns", "type": "local" },
      { "tag": "remote-dns", "type": "tls", "server": "1.1.1.1", "detour": "everyproxy" }
    ],
    "final": "local-dns",
    "strategy": "ipv4_only"
  },
  "route": {
    "auto_detect_interface": true,
    "default_domain_resolver": "local-dns",
    "final": "${FINAL}",
    "rules": [
      { "protocol": "dns", "action": "hijack-dns" }
      ${TWINFI_RULE}
      ,{ "ip_is_private": true, "action": "route", "outbound": "direct" }
      ${SOME_EXTRA_RULE}
    ]
  }
}
EOF

# 5. Run sing-box (automatically creates & tears down TUN + routes)
sudo sing-box run -c "$CONF"
