#!/bin/bash
# Saare RGL network containers ke /etc/hosts entries refresh karo

set -euo pipefail

refresh_ip() {
    local HOSTNAME=$1
    local NEW_IP
    NEW_IP=$(docker inspect "$HOSTNAME" \
        --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' \
        2>/dev/null | head -1)
    
    [ -z "$NEW_IP" ] && echo "SKIP: $HOSTNAME (not running)" && return 0

    if grep -q "$HOSTNAME" /etc/hosts; then
        sudo sed -i "s/.*${HOSTNAME}/${NEW_IP} ${HOSTNAME}/" /etc/hosts
    else
        echo "$NEW_IP $HOSTNAME" | sudo tee -a /etc/hosts > /dev/null
    fi
    echo "OK: $HOSTNAME → $NEW_IP"
}

echo "=== Refreshing /etc/hosts ==="

# Orderers
refresh_ip "orderer0.rgl-network.internal"
refresh_ip "orderer1.rgl-network.internal"
refresh_ip "orderer2.rgl-network.internal"

# RGL core
refresh_ip "ca.rgl.internal"
refresh_ip "tlsca.rgl.internal"
refresh_ip "peer0.rgl.internal"
refresh_ip "couchdb0.rgl.internal"

# Buyers — buyers.json se dynamically
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUYERS_FILE="$ROOT_DIR/network/buyers.json"

if [ -f "$BUYERS_FILE" ] && command -v jq &>/dev/null; then
    jq -r '.buyers[].id' "$BUYERS_FILE" 2>/dev/null | while read -r BUYER_ID; do
        refresh_ip "peer0.${BUYER_ID}.internal"
        refresh_ip "couchdb0.${BUYER_ID}.internal"
        refresh_ip "interca.${BUYER_ID}.internal"
    done
fi

# Duplicate lines remove karo
sudo awk '!seen[$0]++' /etc/hosts > /tmp/hosts.clean
sudo cp /tmp/hosts.clean /etc/hosts

echo "=== Done ==="
cat /etc/hosts | grep -v "^#\|^$\|^127\|^::1\|^fe80"
