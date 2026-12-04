#!/bin/bash
# Installs and starts the inbound IPv6 block. Run: sudo bash ~/ipv6-block/install.sh
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
S=/home/minipc/ipv6-block
nft -c -f "$S/ipv6-inbound-block.nft"
install -d -m 755 /etc/minipc
install -m 644 "$S/ipv6-inbound-block.nft" /etc/minipc/ipv6-inbound-block.nft
install -m 644 "$S/ipv6-inbound-block.service" /etc/systemd/system/ipv6-inbound-block.service
systemctl daemon-reload
systemctl enable --now ipv6-inbound-block.service
systemctl is-active ipv6-inbound-block.service
nft list table ip6 minipc_ipv6_block
echo done
