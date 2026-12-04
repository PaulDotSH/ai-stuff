#!/bin/bash
# runs inside `unshare -rn`: a private network namespace, nothing outside is affected
cd "$(dirname "$0")"
ip link set lo up
echo "== check mode:"; nft -c -f ipv6-inbound-block.nft && echo ok
echo "== load twice (reload must work):"; nft -f ipv6-inbound-block.nft && nft -f ipv6-inbound-block.nft && echo ok
echo "== behaviour, loopback not exempt:"; nft -f test-no-lo.nft
python3 -m http.server 8765 --bind :: >/dev/null 2>&1 & S=$!; sleep 1
printf "  IPv6 [::1]:8765 -> "; curl -s -m 3 -o /dev/null -w "%{http_code}\n" "http://[::1]:8765/" || echo "blocked (timeout)"
printf "  IPv4 127.0.0.1:8765 -> "; curl -s -m 3 -o /dev/null -w "%{http_code}\n" "http://127.0.0.1:8765/"
python3 -c "import socket;s=socket.socket(socket.AF_INET6,socket.SOCK_DGRAM);s.sendto(b'x',('::1',9999))"
nft list table ip6 minipc_ipv6_block | grep -E "counter packets" | sed -E 's/^\s+//'
kill $S
echo "== the real file again, loopback exempt:"; nft -f ipv6-inbound-block.nft
printf "  IPv6 [::1] with lo exempt -> "; python3 -m http.server 8766 --bind :: >/dev/null 2>&1 & S=$!; sleep 1; curl -s -m 3 -o /dev/null -w "%{http_code}\n" "http://[::1]:8766/"; kill $S
