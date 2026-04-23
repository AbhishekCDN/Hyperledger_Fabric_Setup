#!/bin/bash
source ~/Desktop/html/Learning/TLG_Fabric/rgl-fabric-network/env.sh

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "      FABRIC NETWORK HEALTH REPORT      "
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# 1. Containers
echo ""
echo "📦 CONTAINERS:"
docker ps --format "  {{.Names}}: {{.Status}}" | grep -E "orderer|peer|ca"

# 2. Raft Leader (fixed)
echo ""
echo "🏆 RAFT LEADER:"
LEADER_FOUND=false
for i in 0 1 2; do
  IS_LEADER=$(docker logs orderer${i}.rgl-network.internal 2>&1 | \
    grep "Raft leader changed" | tail -1 | grep -o "\-> [0-9]*")
  MY_NODE=$(docker logs orderer${i}.rgl-network.internal 2>&1 | \
    grep -o "node=[0-9]*" | head -1 | grep -o "[0-9]*")
  LEADER_NODE=$(echo $IS_LEADER | grep -o "[0-9]*")
  
  if [ "$MY_NODE" = "$LEADER_NODE" ] && [ -n "$LEADER_NODE" ]; then
    echo "  orderer${i} (node=$MY_NODE) = ⭐ LEADER"
    LEADER_FOUND=true
  else
    echo "  orderer${i} (node=$MY_NODE) = follower"
  fi
done

# 3. Channel Height
echo ""
echo "📊 CHANNEL HEIGHT:"
source ./env.sh > /dev/null 2>&1
RGL_HEIGHT=$(peer channel getinfo -c ch-rgl-ak47 \
  --tls --cafile $ORDERER_CA 2>&1 | grep "height" | \
  python3 -c "import sys,json; d=json.loads(sys.stdin.read().split('Blockchain info: ')[1]); print(d['height'])" 2>/dev/null)
echo "  peer0.rgl.internal  : block height = $RGL_HEIGHT"

# ak47 height
export CORE_PEER_LOCALMSPID="Ak47MSP"
export CORE_PEER_ADDRESS=peer0.ak47.internal:9051
export CORE_PEER_MSPCONFIGPATH=$FABRIC_PROJECT_ROOT/network/crypto-material/peerOrganizations/ak47.internal/users/Admin@ak47.internal/msp
export CORE_PEER_TLS_ROOTCERT_FILE=$FABRIC_PROJECT_ROOT/network/crypto-material/peerOrganizations/ak47.internal/peers/peer0.ak47.internal/tls/ca.crt
AK47_HEIGHT=$(peer channel getinfo -c ch-rgl-ak47 \
  --tls --cafile $ORDERER_CA 2>&1 | grep "height" | \
  python3 -c "import sys,json; d=json.loads(sys.stdin.read().split('Blockchain info: ')[1]); print(d['height'])" 2>/dev/null)
echo "  peer0.ak47.internal : block height = $AK47_HEIGHT"

[ "$RGL_HEIGHT" = "$AK47_HEIGHT" ] && \
  echo "  ✅ Both peers in sync!" || \
  echo "  ⚠️  Peers out of sync!"

# 4. TLS
echo ""
echo "🔐 TLS STATUS:"
RGL_TLS=$(docker inspect peer0.rgl.internal 2>/dev/null | grep "TLS_ENABLED" | grep -o "true\|false")
AK47_TLS=$(docker inspect peer0.ak47.internal 2>/dev/null | grep "TLS_ENABLED" | grep -o "true\|false")
echo "  peer0.rgl.internal  : TLS = $RGL_TLS"
echo "  peer0.ak47.internal : TLS = $AK47_TLS"

# 5. Gossip Membership
echo ""
echo "🤝 GOSSIP MEMBERSHIP:"
GOSSIP_OK=$(docker logs peer0.rgl.internal 2>&1 | \
  grep "Membership view has changed" | tail -1)
[ -n "$GOSSIP_OK" ] && echo "  $GOSSIP_OK" || echo "  ⚠️ No membership changes found"

# 6. Chaincode
echo ""
echo "📋 CHAINCODE:"
source ./env.sh > /dev/null 2>&1
peer lifecycle chaincode querycommitted \
  -C ch-rgl-ak47 --tls --cafile $ORDERER_CA 2>&1 | \
  grep -v "^2026" | sed 's/^/  /'

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
