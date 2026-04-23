#!/bin/bash
# RGL Fabric Network — Environment Variables
# Usage: source ./env.sh

export FABRIC_PROJECT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH=$FABRIC_PROJECT_ROOT/bin:$PATH
export FABRIC_CFG_PATH=$FABRIC_PROJECT_ROOT/network/config

# ── RGL Admin Peer Variables ──────────────────────────────────
# ACTUAL hostname use karo — TLS cert isi ke liye bana hai
export CORE_PEER_LOCALMSPID="RGLMSP"
export CORE_PEER_MSPCONFIGPATH=$FABRIC_PROJECT_ROOT/network/crypto-material/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp
export CORE_PEER_ADDRESS=peer0.rgl.internal:7051        # ← localhost nahi
export CORE_PEER_TLS_ENABLED=true
export CORE_PEER_TLS_ROOTCERT_FILE=$FABRIC_PROJECT_ROOT/network/crypto-material/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt

# ── Orderer Variables ─────────────────────────────────────────
export ORDERER_ADDRESS=orderer0.rgl-network.internal:7050   # ← localhost nahi
export ORDERER_CA=$FABRIC_PROJECT_ROOT/network/crypto-material/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem

echo "✅ RGL Fabric Environment Loaded"
echo "   FABRIC_PROJECT_ROOT : $FABRIC_PROJECT_ROOT"
echo "   PEER ADDRESS        : $CORE_PEER_ADDRESS"
echo "   ORDERER ADDRESS     : $ORDERER_ADDRESS"
echo "   peer binary         : $(which peer)"
