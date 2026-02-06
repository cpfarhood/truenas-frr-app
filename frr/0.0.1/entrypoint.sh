#!/bin/sh
set -e

# Determine BFD state
BFD_STATE="no"
if [ "${ENABLE_BFD}" = "true" ]; then
    BFD_STATE="yes"
fi

# Generate daemons file
echo "Generating /etc/frr/daemons..."
cat > /etc/frr/daemons <<EOF
bgpd=yes
ospfd=no
ospf6d=no
ripd=no
ripngd=no
isisd=no
fabricd=no
pimd=no
ldpd=no
nhrpd=no
eigrp=no
babeld=no
sharpd=no
pbrd=no
bfdd=${BFD_STATE}
vrrpd=no
pathd=no
EOF
chown frr:frr /etc/frr/daemons

# Enable IP Forwarding
# Since we are privileged and hostNetwork, this enables it on the host
sysctl -w net.ipv4.ip_forward=1
# sysctl -w net.ipv6.conf.all.forwarding=1

# Generate frr.conf
echo "Generating /etc/frr/frr.conf..."
cat > /etc/frr/frr.conf <<EOF
!
frr version 10.3
frr defaults traditional
hostname truenas-frr
log stdout
no ipv6 forwarding
!
router bgp ${BGP_AS}
 bgp router-id ${BGP_ROUTER_ID}
 no bgp ebgp-requires-policy
EOF

# Process Neighbors and Networks via Python, with strict JSON validation
python3 -c "
import os
import json
import sys

enable_bfd = os.environ.get('ENABLE_BFD', 'false') == 'true'
neighbors_json = os.environ.get('FRR_NEIGHBORS_JSON', '[]')
networks_json = os.environ.get('FRR_NETWORKS_JSON', '[]')

if not neighbors_json:
    neighbors_json = '[]'
if not networks_json:
    networks_json = '[]'

try:
    neighbors = json.loads(neighbors_json)
except json.JSONDecodeError as e:
    print(f'FATAL: Failed to parse FRR_NEIGHBORS_JSON: {e}', file=sys.stderr)
    sys.exit(1)

try:
    networks = json.loads(networks_json)
except json.JSONDecodeError as e:
    print(f'FATAL: Failed to parse FRR_NETWORKS_JSON: {e}', file=sys.stderr)
    sys.exit(1)

print('!')
for n in neighbors:
    ip = n.get('ip')
    remote_as = n.get('asn')
    desc = n.get('description', '')
    password = n.get('password', '')

    if ip and remote_as:
        print(f' neighbor {ip} remote-as {remote_as}')
        if desc:
            print(f' neighbor {ip} description {desc}')
        if password:
            print(f' neighbor {ip} password {password}')
        if enable_bfd:
            print(f' neighbor {ip} bfd')

print('!')
print(' address-family ipv4 unicast')
for net in networks:
    prefix = net.get('prefix')
    if prefix:
        print(f'  network {prefix}')
print(' exit-address-family')

# Extra Config
extra_config = os.environ.get('FRR_EXTRA_CONFIG', '')
if extra_config:
    print('!')
    print(extra_config)

# BFD profile section
if enable_bfd:
    print('!')
    print('bfd')
    print('!')
" >> /etc/frr/frr.conf

chown frr:frr /etc/frr/frr.conf

# Graceful shutdown: trap SIGTERM/SIGINT and stop FRR cleanly
shutdown() {
    echo "Graceful shutdown: stopping FRR daemons..."
    /usr/lib/frr/frrinit.sh stop
    exit 0
}
trap shutdown TERM INT

/usr/lib/frr/frrinit.sh start &
wait "$!"
