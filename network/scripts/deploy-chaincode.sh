# #!/bin/bash
# # =====================================================
# # RGL Fabric Network — Chaincode Deploy Script
# # Usage:
# #   ./deploy-chaincode.sh \
# #     --channel ch-rgl-buyer1 \
# #     --buyer-id buyer1
# #
# # Ya: make deploy-cc CHANNEL=ch-rgl-buyer1 BUYER_ID=buyer1
# # =====================================================

# set -euo pipefail

# # ── Colors ────────────────────────────────────────────────────
# RED='\033[0;31m'
# GREEN='\033[0;32m'
# YELLOW='\033[1;33m'
# CYAN='\033[0;36m'
# NC='\033[0m'

# log_info()    { echo -e "${CYAN}[INFO]${NC}    $1"; }
# log_success() { echo -e "${GREEN}[OK]${NC}      $1"; }
# log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $1"; }
# log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; exit 1; }

# # ── Paths ─────────────────────────────────────────────────────
# SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
# CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
# CC_SRC_PATH="$ROOT_DIR/chaincode/DefenseTradeCC"
# CC_NAME="DefenseTradeCC"
# CC_VERSION="1.0"
# CC_SEQUENCE=1
# CC_LANG="golang"
# CC_PACKAGE="$ROOT_DIR/network/channel-artifacts/${CC_NAME}.tar.gz"

# export PATH="$ROOT_DIR/bin:$PATH"
# export FABRIC_CFG_PATH="$ROOT_DIR/network/config"
# export CORE_PEER_TLS_ENABLED="true"

# # ── Orderer ───────────────────────────────────────────────────
# ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
# ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"

# # ── Input Parse ───────────────────────────────────────────────
# CHANNEL_NAME=""
# BUYER_ID=""

# while [[ $# -gt 0 ]]; do
#     case $1 in
#         --channel)   CHANNEL_NAME="$2"; shift 2 ;;
#         --buyer-id)  BUYER_ID="$2";     shift 2 ;;
#         --cc-name)   CC_NAME="$2";      shift 2 ;;
#         --cc-version) CC_VERSION="$2";  shift 2 ;;
#         --sequence)  CC_SEQUENCE="$2";  shift 2 ;;
#         *) log_error "Unknown arg: $1" ;;
#     esac
# done

# [ -z "$CHANNEL_NAME" ] && log_error "--channel required (e.g. ch-rgl-buyer1)"
# [ -z "$BUYER_ID" ]     && log_error "--buyer-id required (e.g. buyer1)"

# # ── buyers.json se buyer port lo ──────────────────────────────
# BUYER_PEER_PORT=$(jq -r \
#     --arg id "$BUYER_ID" \
#     '.buyers[] | select(.id == $id) | .peerPort' \
#     "$ROOT_DIR/network/buyers.json" 2>/dev/null || echo "")

# [ -z "$BUYER_PEER_PORT" ] && log_error "Buyer '$BUYER_ID' not found in buyers.json"

# BUYER_MSP="${BUYER_ID^}MSP"
# BUYER_DOMAIN="${BUYER_ID}.internal"

# CC_PACKAGE="$ROOT_DIR/network/channel-artifacts/${CC_NAME}.tar.gz"

# # ── RGL peer env ──────────────────────────────────────────────
# set_rgl_env() {
#     export CORE_PEER_LOCALMSPID="RGLMSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#     export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"
# }

# # ── Buyer peer env ────────────────────────────────────────────
# set_buyer_env() {
#     export CORE_PEER_LOCALMSPID="$BUYER_MSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/Admin@${BUYER_DOMAIN}/msp"
#     export CORE_PEER_ADDRESS="peer0.${BUYER_DOMAIN}:${BUYER_PEER_PORT}"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"
# }

# # ─────────────────────────────────────────────────────────────
# echo ""
# echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
# echo -e "${CYAN}║   CHAINCODE DEPLOY: $CC_NAME $(printf '%*s' $((23-${#CC_NAME})) '')║${NC}"
# echo -e "${CYAN}║   Channel : $CHANNEL_NAME $(printf '%*s' $((31-${#CHANNEL_NAME})) '')║${NC}"
# echo -e "${CYAN}║   Buyer   : $BUYER_ID $(printf '%*s' $((35-${#BUYER_ID})) '')║${NC}"
# echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
# echo ""

# # ─────────────────────────────────────────────────────────────
# # STEP 1: Package
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 1: Package Chaincode ══════════════════${NC}"

# if [ -f "$CC_PACKAGE" ]; then
#     log_info "Package already exists — skipping: $CC_PACKAGE"
# else
#     set_rgl_env
#     peer lifecycle chaincode package "$CC_PACKAGE" \
#         --path "$CC_SRC_PATH" \
#         --lang "$CC_LANG" \
#         --label "${CC_NAME}_${CC_VERSION}"

#     [ -f "$CC_PACKAGE" ] || log_error "Package failed!"
#     log_success "Chaincode packaged: $CC_PACKAGE"
# fi

# # ─────────────────────────────────────────────────────────────
# # STEP 2: Install on RGL Peer
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 2: Install on RGL Peer ════════════════${NC}"
# set_rgl_env

# # Already installed?
# INSTALLED=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
#     grep "${CC_NAME}_${CC_VERSION}" || true)

# if [ -n "$INSTALLED" ]; then
#     log_success "Already installed on RGL — skipping"
#     PACKAGE_ID=$(echo "$INSTALLED" | grep -o 'Package ID: [^,]*' | cut -d' ' -f3)
# else
#     peer lifecycle chaincode install "$CC_PACKAGE"
#     sleep 2
#     PACKAGE_ID=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
#         grep "${CC_NAME}_${CC_VERSION}" | \
#         grep -o 'Package ID: [^,]*' | cut -d' ' -f3)
#     log_success "Installed on RGL peer ✓"
# fi

# log_info "Package ID: $PACKAGE_ID"
# [ -z "$PACKAGE_ID" ] && log_error "Package ID not found after install"

# # ─────────────────────────────────────────────────────────────
# # STEP 3: Install on Buyer Peer
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 3: Install on Buyer Peer ($BUYER_ID) ═══${NC}"
# set_buyer_env

# BUYER_INSTALLED=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
#     grep "${CC_NAME}_${CC_VERSION}" || true)

# if [ -n "$BUYER_INSTALLED" ]; then
#     log_success "Already installed on $BUYER_ID — skipping"
# else
#     peer lifecycle chaincode install "$CC_PACKAGE"
#     sleep 2
#     log_success "Installed on $BUYER_ID peer ✓"
# fi

# # ─────────────────────────────────────────────────────────────
# # STEP 4: Approve — RGL
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 4: Approve by RGL ═════════════════════${NC}"
# set_rgl_env

# # Already approved?
# RGL_APPROVED=$(peer lifecycle chaincode checkcommitreadiness \
#     --channelID "$CHANNEL_NAME" \
#     --name "$CC_NAME" \
#     --version "$CC_VERSION" \
#     --sequence "$CC_SEQUENCE" \
#     --tls --cafile "$ORDERER_CA" 2>/dev/null | \
#     grep "RGLMSP: true" || true)

# if [ -n "$RGL_APPROVED" ]; then
#     log_success "RGL already approved — skipping"
# else
#     log_success "RGL not approved — approving now${CHANNEL_NAME}"

#     peer lifecycle chaincode approveformyorg \
#         -o "$ORDERER_ADDRESS" \
#         --ordererTLSHostnameOverride orderer0.rgl-network.internal \
#         --channelID "$CHANNEL_NAME" \
#         --name "$CC_NAME" \
#         --version "$CC_VERSION" \
#         --package-id "$PACKAGE_ID" \
#         --sequence "$CC_SEQUENCE" \
#         --tls --cafile "$ORDERER_CA"
#     log_success "RGL approved ✓"
# fi

# # ─────────────────────────────────────────────────────────────
# # STEP 5: Approve — Buyer
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 5: Approve by Buyer ($BUYER_ID) ════════${NC}"
# set_buyer_env

# BUYER_APPROVED=$(peer lifecycle chaincode checkcommitreadiness \
#     --channelID "$CHANNEL_NAME" \
#     --name "$CC_NAME" \
#     --version "$CC_VERSION" \
#     --sequence "$CC_SEQUENCE" \
#     --tls --cafile "$ORDERER_CA" 2>/dev/null | \
#     grep "${BUYER_MSP}: true" || true)

# if [ -n "$BUYER_APPROVED" ]; then
#     log_success "$BUYER_ID already approved — skipping"
# else
#     peer lifecycle chaincode approveformyorg \
#         -o "$ORDERER_ADDRESS" \
#         --channelID "$CHANNEL_NAME" \
#         --name "$CC_NAME" \
#         --version "$CC_VERSION" \
#         --package-id "$PACKAGE_ID" \
#         --sequence "$CC_SEQUENCE" \
#         --tls --cafile "$ORDERER_CA"
#     log_success "$BUYER_ID approved ✓"
# fi

# # ─────────────────────────────────────────────────────────────
# # STEP 6: Commit Readiness Check
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 6: Commit Readiness Check ════════════${NC}"
# set_rgl_env

# peer lifecycle chaincode checkcommitreadiness \
#     --channelID "$CHANNEL_NAME" \
#     --name "$CC_NAME" \
#     --version "$CC_VERSION" \
#     --sequence "$CC_SEQUENCE" \
#     --tls --cafile "$ORDERER_CA" \
#     --output json

# # ─────────────────────────────────────────────────────────────
# # STEP 7: Commit
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 7: Commit Chaincode ═══════════════════${NC}"
# set_rgl_env

# # Already committed?
# COMMITTED=$(peer lifecycle chaincode querycommitted \
#     --channelID "$CHANNEL_NAME" \
#     --name "$CC_NAME" \
#     --tls --cafile "$ORDERER_CA" 2>/dev/null | \
#     grep "Version: $CC_VERSION, Sequence: $CC_SEQUENCE" || true)

# if [ -n "$COMMITTED" ]; then
#     log_success "Already committed — skipping"
# else
#     peer lifecycle chaincode commit \
#         -o "$ORDERER_ADDRESS" \
#         --channelID "$CHANNEL_NAME" \
#         --name "$CC_NAME" \
#         --version "$CC_VERSION" \
#         --sequence "$CC_SEQUENCE" \
#         --tls --cafile "$ORDERER_CA" \
#         --peerAddresses "peer0.rgl.internal:7051" \
#         --tlsRootCertFiles "$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt" \
#         --peerAddresses "peer0.${BUYER_DOMAIN}:${BUYER_PEER_PORT}" \
#         --tlsRootCertFiles "$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"

#     sleep 3
#     log_success "Chaincode committed ✓"
# fi

# # ─────────────────────────────────────────────────────────────
# # STEP 8: Verify
# # ─────────────────────────────────────────────────────────────
# echo -e "${CYAN}══ STEP 8: Verify ═════════════════════════════${NC}"
# set_rgl_env

# peer lifecycle chaincode querycommitted \
#     --channelID "$CHANNEL_NAME" \
#     --name "$CC_NAME" \
#     --tls --cafile "$ORDERER_CA"

# echo ""
# echo -e "${GREEN}╔══════════════════════════════════════════════╗${NC}"
# echo -e "${GREEN}║  🎉 CHAINCODE DEPLOYED SUCCESSFULLY!         ║${NC}"
# echo -e "${GREEN}║                                              ║${NC}"
# echo -e "${GREEN}║  CC Name  : $CC_NAME $(printf '%*s' $((31-${#CC_NAME})) '')║${NC}"
# echo -e "${GREEN}║  Channel  : $CHANNEL_NAME $(printf '%*s' $((31-${#CHANNEL_NAME})) '')║${NC}"
# echo -e "${GREEN}║  Version  : $CC_VERSION $(printf '%*s' $((34-${#CC_VERSION})) '')║${NC}"
# echo -e "${GREEN}║  Sequence : $CC_SEQUENCE $(printf '%*s' $((34-${#CC_SEQUENCE:-1})) '')║${NC}"
# echo -e "${GREEN}╚══════════════════════════════════════════════╝${NC}"
# echo ""



#!/bin/bash
# =====================================================
# RGL Fabric Network — Chaincode Deploy Script
# Usage:
#   ./deploy-chaincode.sh \
#     --channel ch-rgl-buyer1 \
#     --buyer-id buyer1
#
# Ya: make deploy-cc CHANNEL=ch-rgl-buyer1 BUYER_ID=buyer1
# =====================================================

set -euo pipefail

# ── Colors ────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()    { echo -e "${CYAN}[INFO]${NC}    $1"; }
log_success() { echo -e "${GREEN}[OK]${NC}      $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; exit 1; }

# ── Paths ─────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
CC_SRC_PATH="$ROOT_DIR/chaincode/DefenseTradeCC"
CC_NAME="DefenseTradeCC"
CC_VERSION="1.0"
CC_SEQUENCE=1
CC_LANG="golang"
CC_PACKAGE="$ROOT_DIR/network/channel-artifacts/${CC_NAME}.tar.gz"

export PATH="$ROOT_DIR/bin:$PATH"
export FABRIC_CFG_PATH="$ROOT_DIR/network/config"
export CORE_PEER_TLS_ENABLED="true"

# ── Orderer ───────────────────────────────────────────────────
ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"

# ── Input Parse ───────────────────────────────────────────────
CHANNEL_NAME=""
BUYER_ID=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --channel)   CHANNEL_NAME="$2"; shift 2 ;;
        --buyer-id)  BUYER_ID="$2";     shift 2 ;;
        --cc-name)   CC_NAME="$2";      shift 2 ;;
        --cc-version) CC_VERSION="$2";  shift 2 ;;
        --sequence)  CC_SEQUENCE="$2";  shift 2 ;;
        *) log_error "Unknown arg: $1" ;;
    esac
done

[ -z "$CHANNEL_NAME" ] && log_error "--channel required (e.g. ch-rgl-buyer1)"
[ -z "$BUYER_ID" ]     && log_error "--buyer-id required (e.g. buyer1)"

# ── buyers.json se buyer port lo ──────────────────────────────
BUYER_PEER_PORT=$(jq -r \
    --arg id "$BUYER_ID" \
    '.buyers[] | select(.id == $id) | .peerPort' \
    "$ROOT_DIR/network/buyers.json" 2>/dev/null || echo "")

[ -z "$BUYER_PEER_PORT" ] && log_error "Buyer '$BUYER_ID' not found in buyers.json"

BUYER_MSP="${BUYER_ID^}MSP"
BUYER_DOMAIN="${BUYER_ID}.internal"

CC_PACKAGE="$ROOT_DIR/network/channel-artifacts/${CC_NAME}.tar.gz"

# ── RGL peer env ──────────────────────────────────────────────
set_rgl_env() {
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"
}

# ── Buyer peer env ────────────────────────────────────────────
set_buyer_env() {
    export CORE_PEER_LOCALMSPID="$BUYER_MSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/Admin@${BUYER_DOMAIN}/msp"
    # ✅ FIX: Docker port mapping 127.0.0.1 pe bind hoti hai (0.0.0.0 nahi)
    # isliye hostname ki jagah localhost:PEER_PORT use karo
    export CORE_PEER_ADDRESS="localhost:${BUYER_PEER_PORT}"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"
}

# ─────────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   CHAINCODE DEPLOY: $CC_NAME $(printf '%*s' $((23-${#CC_NAME})) '')║${NC}"
echo -e "${CYAN}║   Channel : $CHANNEL_NAME $(printf '%*s' $((31-${#CHANNEL_NAME})) '')║${NC}"
echo -e "${CYAN}║   Buyer   : $BUYER_ID $(printf '%*s' $((35-${#BUYER_ID})) '')║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
echo ""

# ─────────────────────────────────────────────────────────────
# STEP 1: Package
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 1: Package Chaincode ══════════════════${NC}"

if [ -f "$CC_PACKAGE" ]; then
    log_info "Package already exists — skipping: $CC_PACKAGE"
else
    set_rgl_env
    peer lifecycle chaincode package "$CC_PACKAGE" \
        --path "$CC_SRC_PATH" \
        --lang "$CC_LANG" \
        --label "${CC_NAME}_${CC_VERSION}"

    [ -f "$CC_PACKAGE" ] || log_error "Package failed!"
    log_success "Chaincode packaged: $CC_PACKAGE"
fi

# ─────────────────────────────────────────────────────────────
# STEP 2: Install on RGL Peer
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 2: Install on RGL Peer ════════════════${NC}"
set_rgl_env

# Already installed?
INSTALLED=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
    grep "${CC_NAME}_${CC_VERSION}" || true)

if [ -n "$INSTALLED" ]; then
    log_success "Already installed on RGL — skipping"
    PACKAGE_ID=$(echo "$INSTALLED" | grep -o 'Package ID: [^,]*' | cut -d' ' -f3)
else
    peer lifecycle chaincode install "$CC_PACKAGE"
    sleep 2
    PACKAGE_ID=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
        grep "${CC_NAME}_${CC_VERSION}" | \
        grep -o 'Package ID: [^,]*' | cut -d' ' -f3)
    log_success "Installed on RGL peer ✓"
fi

log_info "Package ID: $PACKAGE_ID"
[ -z "$PACKAGE_ID" ] && log_error "Package ID not found after install"

# ─────────────────────────────────────────────────────────────
# STEP 3: Install on Buyer Peer
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 3: Install on Buyer Peer ($BUYER_ID) ═══${NC}"
set_buyer_env

BUYER_INSTALLED=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
    grep "${CC_NAME}_${CC_VERSION}" || true)

if [ -n "$BUYER_INSTALLED" ]; then
    log_success "Already installed on $BUYER_ID — skipping"
else
    peer lifecycle chaincode install "$CC_PACKAGE"
    sleep 2
    log_success "Installed on $BUYER_ID peer ✓"
fi

# ─────────────────────────────────────────────────────────────
# STEP 4: Approve — RGL
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 4: Approve by RGL ═════════════════════${NC}"
set_rgl_env

# Already approved?
RGL_APPROVED=$(peer lifecycle chaincode checkcommitreadiness \
    --channelID "$CHANNEL_NAME" \
    --name "$CC_NAME" \
    --version "$CC_VERSION" \
    --sequence "$CC_SEQUENCE" \
    --tls --cafile "$ORDERER_CA" 2>/dev/null | \
    grep "RGLMSP: true" || true)

if [ -n "$RGL_APPROVED" ]; then
    log_success "RGL already approved — skipping"
else
    log_success "RGL not approved — approving now${CHANNEL_NAME}"

    peer lifecycle chaincode approveformyorg \
        -o "$ORDERER_ADDRESS" \
        --ordererTLSHostnameOverride orderer0.rgl-network.internal \
        --channelID "$CHANNEL_NAME" \
        --name "$CC_NAME" \
        --version "$CC_VERSION" \
        --package-id "$PACKAGE_ID" \
        --sequence "$CC_SEQUENCE" \
        --tls --cafile "$ORDERER_CA"
    log_success "RGL approved ✓"
fi

# ─────────────────────────────────────────────────────────────
# STEP 5: Approve — Buyer
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 5: Approve by Buyer ($BUYER_ID) ════════${NC}"
set_buyer_env

BUYER_APPROVED=$(peer lifecycle chaincode checkcommitreadiness \
    --channelID "$CHANNEL_NAME" \
    --name "$CC_NAME" \
    --version "$CC_VERSION" \
    --sequence "$CC_SEQUENCE" \
    --tls --cafile "$ORDERER_CA" 2>/dev/null | \
    grep "${BUYER_MSP}: true" || true)

if [ -n "$BUYER_APPROVED" ]; then
    log_success "$BUYER_ID already approved — skipping"
else
    peer lifecycle chaincode approveformyorg \
        -o "$ORDERER_ADDRESS" \
        --channelID "$CHANNEL_NAME" \
        --name "$CC_NAME" \
        --version "$CC_VERSION" \
        --package-id "$PACKAGE_ID" \
        --sequence "$CC_SEQUENCE" \
        --tls --cafile "$ORDERER_CA"
    log_success "$BUYER_ID approved ✓"
fi

# ─────────────────────────────────────────────────────────────
# STEP 6: Commit Readiness Check
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 6: Commit Readiness Check ════════════${NC}"
set_rgl_env

peer lifecycle chaincode checkcommitreadiness \
    --channelID "$CHANNEL_NAME" \
    --name "$CC_NAME" \
    --version "$CC_VERSION" \
    --sequence "$CC_SEQUENCE" \
    --tls --cafile "$ORDERER_CA" \
    --output json

# ─────────────────────────────────────────────────────────────
# STEP 7: Commit
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 7: Commit Chaincode ═══════════════════${NC}"
set_rgl_env

# Already committed?
COMMITTED=$(peer lifecycle chaincode querycommitted \
    --channelID "$CHANNEL_NAME" \
    --name "$CC_NAME" \
    --tls --cafile "$ORDERER_CA" 2>/dev/null | \
    grep "Version: $CC_VERSION, Sequence: $CC_SEQUENCE" || true)

if [ -n "$COMMITTED" ]; then
    log_success "Already committed — skipping"
else
    peer lifecycle chaincode commit \
        -o "$ORDERER_ADDRESS" \
        --channelID "$CHANNEL_NAME" \
        --name "$CC_NAME" \
        --version "$CC_VERSION" \
        --sequence "$CC_SEQUENCE" \
        --tls --cafile "$ORDERER_CA" \
        --peerAddresses "peer0.rgl.internal:7051" \
        --tlsRootCertFiles "$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt" \
        --peerAddresses "localhost:${BUYER_PEER_PORT}" \
        --tlsRootCertFiles "$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"

    sleep 3
    log_success "Chaincode committed ✓"
fi

# ─────────────────────────────────────────────────────────────
# STEP 8: Verify
# ─────────────────────────────────────────────────────────────
echo -e "${CYAN}══ STEP 8: Verify ═════════════════════════════${NC}"
set_rgl_env

peer lifecycle chaincode querycommitted \
    --channelID "$CHANNEL_NAME" \
    --name "$CC_NAME" \
    --tls --cafile "$ORDERER_CA"

echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  🎉 CHAINCODE DEPLOYED SUCCESSFULLY!         ║${NC}"
echo -e "${GREEN}║                                              ║${NC}"
echo -e "${GREEN}║  CC Name  : $CC_NAME $(printf '%*s' $((31-${#CC_NAME})) '')║${NC}"
echo -e "${GREEN}║  Channel  : $CHANNEL_NAME $(printf '%*s' $((31-${#CHANNEL_NAME})) '')║${NC}"
echo -e "${GREEN}║  Version  : $CC_VERSION $(printf '%*s' $((34-${#CC_VERSION})) '')║${NC}"
echo -e "${GREEN}║  Sequence : $CC_SEQUENCE $(printf '%*s' $((34-${#CC_SEQUENCE:-1})) '')║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════╝${NC}"
echo ""