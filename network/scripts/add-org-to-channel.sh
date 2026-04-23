#!/bin/bash
# =====================================================
# RGL Fabric — Add Org to Existing Channel
# Usage:
#   ./add-org-to-channel.sh \
#     --channel ch-rgl-buyer1 \
#     --new-org buyer2
#
# Kya karta hai:
#   1. New org ka MSP channel config mein add karo
#   2. TLS certs (root + intermediate) fix karo
#   3. New org peer channel join kare
#   4. Anchor peer set karo
#   5. PDC collections_config.json update karo
#   6. Chaincode upgrade karo (new org endorse kar sake)
# =====================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib/utils.sh"
source "$SCRIPT_DIR/lib/channel.sh"

export FABRIC_PROJECT_ROOT="$ROOT_DIR"
export PATH="$ROOT_DIR/bin:$PATH"
export FABRIC_CFG_PATH="$ROOT_DIR/network/config"

CHANNEL_NAME=""
NEW_ORG_ID=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --channel)  CHANNEL_NAME="$2"; shift 2 ;;
        --new-org)  NEW_ORG_ID="$2";   shift 2 ;;
        *) log_error "Unknown argument: $1" ;;
    esac
done

# ─────────────────────────────────────────────────────────────
# Validation
# ─────────────────────────────────────────────────────────────
validate_inputs() {
    [ -z "$CHANNEL_NAME" ] && log_error "--channel required (e.g. ch-rgl-buyer1)"
    [ -z "$NEW_ORG_ID" ]   && log_error "--new-org required (e.g. buyer2)"

    NEW_ORG_DOMAIN="${NEW_ORG_ID}.internal"
    NEW_ORG_MSP="${NEW_ORG_ID^}MSP"  # buyer2 → Buyer2MSP

    CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    ARTIFACTS_DIR="$ROOT_DIR/network/channel-artifacts"
    ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
    ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt"

    # Crypto exist karta hai?
    local PEER_CERT="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/peers/peer0.$NEW_ORG_DOMAIN/msp/signcerts/cert.pem"
    [ -f "$PEER_CERT" ] || log_error "Crypto not found for $NEW_ORG_ID — pehle buyer onboard karo: ./add-buyer.sh --buyer-id $NEW_ORG_ID"

    # Peer running hai?
    docker ps --format '{{.Names}}' | grep -q "peer0.$NEW_ORG_DOMAIN" || \
        log_error "peer0.$NEW_ORG_DOMAIN is not running — pehle containers start karo"

    # Channel exist karta hai?
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    peer channel fetch config /tmp/check_channel.pb \
        -c "$CHANNEL_NAME" \
        -o "$ORDERER_ADDRESS" \
        --tls --cafile "$ORDERER_CA" 2>/dev/null || \
        log_error "Channel $CHANNEL_NAME not found on orderer"

    # Already member hai?
    MEMBERS=$(configtxlator proto_decode \
        --input /tmp/check_channel.pb \
        --type common.Block 2>/dev/null | \
        jq -r '.data.data[0].payload.data.config.channel_group.groups.Application.groups | keys[]' 2>/dev/null)

    if echo "$MEMBERS" | grep -q "^${NEW_ORG_MSP}$"; then
        log_error "$NEW_ORG_MSP is already a member of $CHANNEL_NAME"
    fi

    log_success "Inputs validated ✓"
    log_info "  Channel    : $CHANNEL_NAME"
    log_info "  New Org    : $NEW_ORG_ID ($NEW_ORG_MSP)"
    log_info "  Domain     : $NEW_ORG_DOMAIN"
    log_info "  Members now: $MEMBERS"
}

# ─────────────────────────────────────────────────────────────
# Step 1: Channel config mein new org add karo
# ─────────────────────────────────────────────────────────────
add_org_to_channel_config() {
    log_step "CHANNEL-CONFIG: Adding $NEW_ORG_MSP to $CHANNEL_NAME"

    local TMP_DIR="/tmp/rgl-add-org-${NEW_ORG_MSP}-${CHANNEL_NAME}"
    rm -rf "$TMP_DIR"
    mkdir -p "$TMP_DIR"

    local CONFIG_PB="$TMP_DIR/config.pb"
    local CONFIG_JSON="$TMP_DIR/config.json"
    local MOD_JSON="$TMP_DIR/config-mod.json"
    local ORIG_PB="$TMP_DIR/orig.pb"
    local MOD_PB="$TMP_DIR/mod.pb"
    local DELTA_PB="$TMP_DIR/delta.pb"
    local DELTA_JSON="$TMP_DIR/delta.json"
    local ENVELOPE_JSON="$TMP_DIR/envelope.json"
    local ENVELOPE_PB="$TMP_DIR/envelope.pb"

    local CMD_OUTPUT CMD_EXIT

    # RGL context
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    # Fetch config
    log_info "Fetching channel config..."
    peer channel fetch config "$CONFIG_PB" \
        -c "$CHANNEL_NAME" -o "$ORDERER_ADDRESS" \
        --tls --cafile "$ORDERER_CA" 2>/dev/null

    configtxlator proto_decode \
        --input "$CONFIG_PB" --type common.Block \
        | jq '.data.data[0].payload.data.config' > "$CONFIG_JSON"

    [ -s "$CONFIG_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Config decode failed"; }

    # New org ka MSP definition generate karo
    log_info "Generating $NEW_ORG_MSP org definition via configtxgen..."

    # configtx.yaml mein org honi chahiye — add karo agar nahi hai
    _ensure_org_in_configtx "$NEW_ORG_ID" "$NEW_ORG_MSP" "$NEW_ORG_DOMAIN"

    local ORG_JSON="$TMP_DIR/org.json"
    configtxgen \
        -configPath "$ROOT_DIR/network/config" \
        -printOrg "$NEW_ORG_MSP" > "$ORG_JSON" 2>/dev/null

    [ -s "$ORG_JSON" ] || { rm -rf "$TMP_DIR"; log_error "configtxgen printOrg failed for $NEW_ORG_MSP"; }

    # Config mein org inject karo
    log_info "Injecting $NEW_ORG_MSP into channel config..."
    python3 - "$CONFIG_JSON" "$ORG_JSON" "$MOD_JSON" "$NEW_ORG_MSP" << 'PYEOF'
import json, sys

with open(sys.argv[1]) as f: config = json.load(f)
with open(sys.argv[2]) as f: org   = json.load(f)

msp = sys.argv[4]
app_groups = config["channel_group"]["groups"]["Application"]["groups"]

if msp in app_groups:
    print(f"[INFO] {msp} already in config — skipping inject")
else:
    app_groups[msp] = org
    print(f"[OK] {msp} injected into Application groups")

with open(sys.argv[3], "w") as f: json.dump(config, f, indent=2)
print("[OK] Modified config saved")
PYEOF

    [ -s "$MOD_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Org inject failed"; }

    # Encode + delta
    configtxlator proto_encode --input "$CONFIG_JSON" \
        --type common.Config > "$ORIG_PB" 2>&1
    configtxlator proto_encode --input "$MOD_JSON" \
        --type common.Config > "$MOD_PB" 2>&1

    CMD_OUTPUT=$(configtxlator compute_update \
        --channel_id "$CHANNEL_NAME" \
        --original "$ORIG_PB" \
        --updated "$MOD_PB" \
        --output "$DELTA_PB" 2>&1)

    if echo "$CMD_OUTPUT" | grep -q "no differences detected"; then
        log_success "$NEW_ORG_MSP already in config — skipping ✓"
        rm -rf "$TMP_DIR"
        return 0
    fi

    [ -s "$DELTA_PB" ] || { echo "$CMD_OUTPUT"; rm -rf "$TMP_DIR"; log_error "compute_update failed"; }

    # Envelope
    configtxlator proto_decode \
        --input "$DELTA_PB" --type common.ConfigUpdate \
        | jq --arg ch "$CHANNEL_NAME" \
          '{"payload":{"header":{"channel_header":{"channel_id":$ch,"type":2}},"data":{"config_update":.}}}' \
        | configtxlator proto_encode \
          --type common.Envelope > "$ENVELOPE_PB" 2>&1

    [ -s "$ENVELOPE_PB" ] || { rm -rf "$TMP_DIR"; log_error "Envelope encode failed"; }

    # Sign — RGL
    peer channel signconfigtx -f "$ENVELOPE_PB" 2>/dev/null

    # Sign — existing channel owner (pehle member jo bhi ho)
    # Original buyer ka MSP nikalo — fresh fetch karo agar MEMBERS empty ho
    if [ -z "${MEMBERS:-}" ]; then
        MEMBERS=$(configtxlator proto_decode             --input /tmp/check_channel.pb             --type common.Block 2>/dev/null |             jq -r '.data.data[0].payload.data.config.channel_group.groups.Application.groups | keys[]' 2>/dev/null || echo "")
    fi
    local ORIG_BUYER_MSP
    ORIG_BUYER_MSP=$(echo "$MEMBERS" | grep -v "RGLMSP" | head -1)

    if [ -n "$ORIG_BUYER_MSP" ]; then
        local ORIG_BUYER_ID="${ORIG_BUYER_MSP%MSP}"
        ORIG_BUYER_ID="${ORIG_BUYER_ID,}"  # Buyer1MSP → buyer1
        local ORIG_BUYER_DOMAIN="${ORIG_BUYER_ID}.internal"

        log_info "Signing with existing member: $ORIG_BUYER_MSP"
        CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$ORIG_BUYER_DOMAIN/users/Admin@$ORIG_BUYER_DOMAIN/msp" \
        CORE_PEER_LOCALMSPID="$ORIG_BUYER_MSP" \
        peer channel signconfigtx -f "$ENVELOPE_PB" 2>/dev/null
    fi

    # Submit
    CMD_OUTPUT=$(peer channel update \
        -f "$ENVELOPE_PB" \
        -c "$CHANNEL_NAME" \
        -o "$ORDERER_ADDRESS" \
        --tls --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true
    [ $CMD_EXIT -eq 0 ] || { echo "$CMD_OUTPUT"; rm -rf "$TMP_DIR"; log_error "Channel update failed (exit: $CMD_EXIT)"; }

    rm -rf "$TMP_DIR"
    log_success "$NEW_ORG_MSP added to $CHANNEL_NAME config ✓"
}

# ─────────────────────────────────────────────────────────────
# Helper: configtx.yaml mein org ensure karo
# ─────────────────────────────────────────────────────────────
_ensure_org_in_configtx() {
    local BUYER_ID=$1
    local BUYER_MSP=$2
    local BUYER_DOMAIN=$3
    local CONFIGTX="$ROOT_DIR/network/config/configtx.yaml"

    if grep -q "Name: ${BUYER_MSP}$" "$CONFIGTX" 2>/dev/null; then
        log_info "$BUYER_MSP already in configtx.yaml ✓"
        return 0
    fi

    log_info "Adding $BUYER_MSP to configtx.yaml..."
    cp "$CONFIGTX" "${CONFIGTX}.bak"

    python3 - "$CONFIGTX" "$BUYER_MSP" "$BUYER_ID" "$BUYER_DOMAIN" \
        "$CRYPTO_DIR" << 'PYEOF'
import sys, re

configtx_path = sys.argv[1]
buyer_msp     = sys.argv[2]
buyer_id      = sys.argv[3]
buyer_domain  = sys.argv[4]
crypto_dir    = sys.argv[5]

with open(configtx_path, "r") as f:
    content = f.read()

org_block = f"""
  - &{buyer_msp}
    Name: {buyer_msp}
    ID: {buyer_msp}
    MSPDir: {crypto_dir}/peerOrganizations/{buyer_domain}/msp
    Policies:
      Readers:
        Type: Signature
        Rule: "OR('{buyer_msp}.admin', '{buyer_msp}.peer', '{buyer_msp}.client')"
      Writers:
        Type: Signature
        Rule: "OR('{buyer_msp}.admin', '{buyer_msp}.client')"
      Admins:
        Type: Signature
        Rule: "OR('{buyer_msp}.admin')"
      Endorsement:
        Type: Signature
        Rule: "OR('{buyer_msp}.peer')"
    AnchorPeers:
      - Host: peer0.{buyer_domain}
        Port: 7051

"""

content = re.sub(
    r'(^Capabilities:)',
    org_block + r'\1',
    content, count=1, flags=re.MULTILINE
)

with open(configtx_path, "w") as f:
    f.write(content)

print(f"[OK] {buyer_msp} added to configtx.yaml")
PYEOF

    log_success "configtx.yaml updated ✓"
}

# ─────────────────────────────────────────────────────────────
# Step 2: TLS certs fix karo (root + intermediate)
# ─────────────────────────────────────────────────────────────
fix_tls_certs() {
    log_step "TLS-FIX: Setting tls certs for $NEW_ORG_MSP in $CHANNEL_NAME"
    _fix_tls_certs_in_channel \
        "$ROOT_DIR" "$CHANNEL_NAME" "$NEW_ORG_MSP" "$NEW_ORG_DOMAIN"
}

# ─────────────────────────────────────────────────────────────
# Step 3: New org peer channel join kare
# ─────────────────────────────────────────────────────────────
join_peer_to_channel() {
    log_step "JOIN: $NEW_ORG_MSP peer joining $CHANNEL_NAME"

    export CORE_PEER_LOCALMSPID="$NEW_ORG_MSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/users/Admin@$NEW_ORG_DOMAIN/msp"
    export CORE_PEER_ADDRESS="peer0.$NEW_ORG_DOMAIN:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/peers/peer0.$NEW_ORG_DOMAIN/tls/ca.crt"

    # Already joined?
    if peer channel list 2>/dev/null | grep -q "^${CHANNEL_NAME}$"; then
        log_success "$NEW_ORG_MSP peer already joined $CHANNEL_NAME ✓"
        return 0
    fi

    # Genesis block fetch karo
    local BLOCK_FILE="/tmp/${CHANNEL_NAME}_genesis.pb"
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    peer channel fetch 0 "$BLOCK_FILE" \
        -c "$CHANNEL_NAME" \
        -o "$ORDERER_ADDRESS" \
        --tls --cafile "$ORDERER_CA" 2>/dev/null

    [ -s "$BLOCK_FILE" ] || log_error "Genesis block fetch failed"

    # Join with new org context
    export CORE_PEER_LOCALMSPID="$NEW_ORG_MSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/users/Admin@$NEW_ORG_DOMAIN/msp"
    export CORE_PEER_ADDRESS="peer0.$NEW_ORG_DOMAIN:7051"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/peers/peer0.$NEW_ORG_DOMAIN/tls/ca.crt"

    local CMD_OUTPUT CMD_EXIT
    CMD_OUTPUT=$(peer channel join -b "$BLOCK_FILE" 2>&1)
    CMD_EXIT=$?

    echo "$CMD_OUTPUT" | grep -E "INFO|Successfully" || true
    [ $CMD_EXIT -eq 0 ] || { echo "$CMD_OUTPUT"; log_error "Peer join failed (exit: $CMD_EXIT)"; }

    sleep 10
    log_success "$NEW_ORG_MSP peer joined $CHANNEL_NAME ✓"
}

# ─────────────────────────────────────────────────────────────
# Step 4: Anchor peer set karo
# ─────────────────────────────────────────────────────────────
set_anchor_peer() {
    log_step "ANCHOR: Setting anchor peer for $NEW_ORG_MSP"

    export CORE_PEER_LOCALMSPID="$NEW_ORG_MSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/users/Admin@$NEW_ORG_DOMAIN/msp"
    export CORE_PEER_TLS_ENABLED="true"

    _set_anchor_peer \
        "$ROOT_DIR" \
        "$CHANNEL_NAME" \
        "$NEW_ORG_MSP" \
        "peer0.$NEW_ORG_DOMAIN" \
        "7051" \
        "peer0.$NEW_ORG_DOMAIN:7051" \
        "$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/peers/peer0.$NEW_ORG_DOMAIN/tls/ca.crt"

    log_success "Anchor peer set for $NEW_ORG_MSP ✓"
}

# ─────────────────────────────────────────────────────────────
# ─────────────────────────────────────────────────────────────
# Step 5: PDC collections update + chaincode upgrade
# ─────────────────────────────────────────────────────────────
update_pdc_and_chaincode() {
    log_step "PDC: Updating collections and upgrading chaincode"

    local CC_PACKAGE="$ARTIFACTS_DIR/DefenseTradeCC.tar.gz"
    local CMD_OUTPUT CMD_EXIT

    [ -f "$CC_PACKAGE" ] || log_error "Chaincode package not found: $CC_PACKAGE"

    # ── Step 5a: Channel ke current members fresh fetch karo ──
    local FRESH_CONFIG_PB="/tmp/fresh_config_${CHANNEL_NAME}.pb"
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    peer channel fetch config "$FRESH_CONFIG_PB" \
        -c "$CHANNEL_NAME" -o "$ORDERER_ADDRESS" \
        --tls --cafile "$ORDERER_CA" 2>/dev/null

    local ALL_MEMBERS
    ALL_MEMBERS=$(configtxlator proto_decode \
        --input "$FRESH_CONFIG_PB" --type common.Block 2>/dev/null | \
        jq -r '.data.data[0].payload.data.config.channel_group.groups.Application.groups | keys[]' 2>/dev/null)

    log_info "Channel members: $(echo $ALL_MEMBERS | tr '\n' ' ')"

    # ── Step 5b: Channel-specific collections banao ───────────
    local CHANNEL_COLLECTIONS="$ARTIFACTS_DIR/collections_config_${CHANNEL_NAME}.json"

    # Python se channel-specific collections generate karo
    python3 << PYEOF
import json, sys

members = """$ALL_MEMBERS""".strip().split()
output_file = "$CHANNEL_COLLECTIONS"

collections = []
for msp in members:
    msp = msp.strip()
    if not msp or msp == "RGLMSP":
        continue
    coll_name = f"RGL{msp}PrivateCollection"
    collections.append({
        "name": coll_name,
        "policy": f"OR('RGLMSP.member', '{msp}.member')",
        "requiredPeerCount": 1,
        "maxPeerCount": 2,
        "blockToLive": 0,
        "memberOnlyRead": True,
        "memberOnlyWrite": True
    })
    print(f"[OK] Collection: {coll_name}")

with open(output_file, "w") as f:
    json.dump(collections, f, indent=2)
print(f"[OK] {len(collections)} collections saved")
PYEOF

    [ -s "$CHANNEL_COLLECTIONS" ] || log_error "Channel collections file empty: $CHANNEL_COLLECTIONS"
    log_success "Channel-specific collections created ✓"

    # ── Step 5c: Current sequence nikalo ──────────────────────
    local CURRENT_SEQ NEW_SEQ
    CURRENT_SEQ=$(peer lifecycle chaincode querycommitted \
        -C "$CHANNEL_NAME" -n "DefenseTradeCC" \
        --tls --cafile "$ORDERER_CA" 2>/dev/null | \
        grep "Sequence:" | grep -o "Sequence: [0-9]*" | grep -o "[0-9]*" || echo "0")
    NEW_SEQ=$(( CURRENT_SEQ + 1 ))
    log_info "Chaincode sequence: $CURRENT_SEQ → $NEW_SEQ"

    # ── Step 5d: Package ID nikalo ────────────────────────────
    local PKG_ID
    PKG_ID=$(peer lifecycle chaincode queryinstalled 2>/dev/null | \
        grep "DefenseTradeCC" | \
        grep -o "Package ID: [^,]*" | sed "s/Package ID: //" | head -1)
    [ -n "$PKG_ID" ] || log_error "DefenseTradeCC package not found"
    log_info "Package ID: $PKG_ID"

    # ── Step 5e: New org pe install karo ──────────────────────
    log_info "Installing chaincode on $NEW_ORG_MSP peer..."
    export CORE_PEER_LOCALMSPID="$NEW_ORG_MSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/users/Admin@$NEW_ORG_DOMAIN/msp"
    export CORE_PEER_ADDRESS="peer0.$NEW_ORG_DOMAIN:7051"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/$NEW_ORG_DOMAIN/peers/peer0.$NEW_ORG_DOMAIN/tls/ca.crt"

    CMD_OUTPUT=$(peer lifecycle chaincode install "$CC_PACKAGE" 2>&1 || true)
    # "already exists" aur "already successfully installed" dono handle karo
    if echo "$CMD_OUTPUT" | grep -qE "already (exists|successfully installed)"; then
        log_success "Chaincode already installed on $NEW_ORG_MSP ✓"
    elif echo "$CMD_OUTPUT" | grep -q "status:200"; then
        log_success "Chaincode installed on $NEW_ORG_MSP ✓"
    else
        # Real error hai
        echo "$CMD_OUTPUT"
        log_error "Install failed on $NEW_ORG_MSP"
    fi

    # ── Step 5f: Saare members approve + peer args build karo ─
    local PEER_ARGS=""

    for MEMBER_MSP in $ALL_MEMBERS; do
        local MEMBER_ID="${MEMBER_MSP%MSP}"
        MEMBER_ID="${MEMBER_ID,}"
        local MEMBER_DOMAIN="${MEMBER_ID}.internal"
        [ "$MEMBER_MSP" = "RGLMSP" ] && MEMBER_DOMAIN="rgl.internal"

        log_info "Approving with $MEMBER_MSP..."
        export CORE_PEER_LOCALMSPID="$MEMBER_MSP"
        export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$MEMBER_DOMAIN/users/Admin@$MEMBER_DOMAIN/msp"
        export CORE_PEER_ADDRESS="peer0.$MEMBER_DOMAIN:7051"
        export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/$MEMBER_DOMAIN/peers/peer0.$MEMBER_DOMAIN/tls/ca.crt"

        CMD_OUTPUT=$(peer lifecycle chaincode approveformyorg             -o "$ORDERER_ADDRESS"             -C "$CHANNEL_NAME"             -n "DefenseTradeCC"             -v "1.0"             --sequence "$NEW_SEQ"             --collections-config "$CHANNEL_COLLECTIONS"             --package-id "$PKG_ID"             --tls --cafile "$ORDERER_CA" 2>&1 || true)
        echo "$CMD_OUTPUT" | grep -E "INFO|txid" || true
        if echo "$CMD_OUTPUT" | grep -q "committed with status (VALID)"; then
            log_success "$MEMBER_MSP approved ✓"
        elif echo "$CMD_OUTPUT" | grep -qiE "error|failed"; then
            echo "$CMD_OUTPUT"
            log_error "Approve failed for $MEMBER_MSP"
        else
            log_success "$MEMBER_MSP approved ✓"
        fi

        PEER_ARGS="$PEER_ARGS --peerAddresses peer0.$MEMBER_DOMAIN:7051"
        PEER_ARGS="$PEER_ARGS --tlsRootCertFiles $CRYPTO_DIR/peerOrganizations/$MEMBER_DOMAIN/peers/peer0.$MEMBER_DOMAIN/tls/ca.crt"
    done

    # ── Step 5g: Commit ───────────────────────────────────────
    log_info "Committing chaincode sequence $NEW_SEQ..."
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    CMD_OUTPUT=$(peer lifecycle chaincode commit         -o "$ORDERER_ADDRESS"         -C "$CHANNEL_NAME"         -n "DefenseTradeCC"         -v "1.0"         --sequence "$NEW_SEQ"         --collections-config "$CHANNEL_COLLECTIONS"         $PEER_ARGS         --tls --cafile "$ORDERER_CA" 2>&1 || true)
    echo "$CMD_OUTPUT" | grep -E "INFO|txid|VALID" || true
    if echo "$CMD_OUTPUT" | grep -q "committed with status (VALID)"; then
        : # success
    elif echo "$CMD_OUTPUT" | grep -qiE "^Error:|failed"; then
        echo "$CMD_OUTPUT"
        log_error "Commit failed"
    fi

    log_success "Chaincode upgraded to sequence $NEW_SEQ with PDC ✓"
    log_info "Collections: $CHANNEL_COLLECTIONS"
}

# ─────────────────────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────────────────────
main() {
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   RGL — Adding Org to Existing Channel               ║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════╝${NC}"
    echo ""

    validate_inputs

    # Step 1: Channel config update
    add_org_to_channel_config

    # Step 2: TLS certs fix
    fix_tls_certs

    # Step 3: Peer join
    join_peer_to_channel

    # Step 4: Anchor peer
    set_anchor_peer

    # Step 5: PDC + chaincode upgrade
    update_pdc_and_chaincode

    echo ""
    echo -e "${GREEN}╔══════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║  SUCCESS: $NEW_ORG_MSP added to $CHANNEL_NAME        ${NC}"
    echo -e "${GREEN}║                                                      ║${NC}"
    echo -e "${GREEN}║  Kya ho gaya:                                        ║${NC}"
    echo -e "${GREEN}║  ✅ Org channel config mein add hua                  ║${NC}"
    echo -e "${GREEN}║  ✅ TLS certs fixed                                  ║${NC}"
    echo -e "${GREEN}║  ✅ Peer joined channel                              ║${NC}"
    echo -e "${GREEN}║  ✅ Anchor peer set                                  ║${NC}"
    echo -e "${GREEN}║  ✅ PDC collections updated                          ║${NC}"
    echo -e "${GREEN}║  ✅ Chaincode upgraded                               ║${NC}"
    echo -e "${GREEN}╚══════════════════════════════════════════════════════╝${NC}"
    echo ""
}

main "$@"