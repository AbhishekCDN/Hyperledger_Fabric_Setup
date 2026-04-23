# #!/bin/bash
# # =====================================================
# # RGL Fabric Network — Channel Operations for Buyer
# # All fixes included:
# #   ✅ configtx.yaml Python se update (sahi jagah)
# #   ✅ System channel consortium update
# #   ✅ configtxlator stdout redirect fix
# #   ✅ Buyer peer port auto-detect (printf fix)
# #   ✅ Anchor peer — Fabric 2.x proper way
# #   ✅ Idempotent — already exists? skip karo
# #   ✅ Buyer join check — buyer context mein
# # =====================================================

# source "$(dirname "${BASH_SOURCE[0]}")/utils.sh"

# # ─────────────────────────────────────────────────────────────
# # PRIVATE: Buyer peer ka actual host port detect karo
# # ─────────────────────────────────────────────────────────────
# _get_buyer_peer_port() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local BUYER_DOMAIN="${BUYER_ID}.internal"
#     local PORT=""

#     # Method 1: buyers.json se
#     PORT=$(get_buyer_info "$ROOT_DIR" "$BUYER_ID" "peerPort" 2>/dev/null)

#     # Method 2: docker port se — head -1 se sirf pehli line lo
#     if [ -z "$PORT" ] || [ "$PORT" = "null" ]; then
#         PORT=$(docker port "peer0.${BUYER_DOMAIN}" 7051 2>/dev/null | \
#             head -1 | \
#             grep -oE '[0-9]+$')
#     fi

#     # Method 3: docker inspect se
#     if [ -z "$PORT" ]; then
#         PORT=$(docker inspect "peer0.${BUYER_DOMAIN}" 2>/dev/null | \
#             python3 -c "
# import json,sys
# data=json.load(sys.stdin)
# ports=data[0]['NetworkSettings']['Ports'].get('7051/tcp',[])
# print(ports[0]['HostPort'] if ports else '')
# " 2>/dev/null)
#     fi

#     # Newline strip karo — tr use karo
#     PORT=$(printf '%s' "${PORT:-9051}" | tr -d '[:space:]')

#     printf '%s' "$PORT"
# }

# # ─────────────────────────────────────────────────────────────
# # PRIVATE: configtx.yaml mein Buyer Org + Profile add karo
# # ─────────────────────────────────────────────────────────────
# _add_buyer_org_to_configtx() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local BUYER_MSP=$3
#     local BUYER_DOMAIN=$4
#     local CONFIGTX="$ROOT_DIR/network/config/configtx.yaml"
#     local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"

#     cp "$CONFIGTX" "${CONFIGTX}.bak"
#     log_info "configtx.yaml backup created ✓"

#     local ORG_EXISTS=false
#     local PROFILE_EXISTS=false

#     grep -q "Name: ${BUYER_MSP}$" "$CONFIGTX" 2>/dev/null    && ORG_EXISTS=true
#     grep -q "^  ch-rgl-${BUYER_ID}:" "$CONFIGTX" 2>/dev/null && PROFILE_EXISTS=true

#     if $ORG_EXISTS && $PROFILE_EXISTS; then
#         log_info "$BUYER_MSP already in configtx.yaml — skipping"
#         return 0
#     fi

#     python3 - "$CONFIGTX" "$BUYER_MSP" "$BUYER_ID" "$BUYER_DOMAIN" "$CRYPTO_DIR" \
#         "$ORG_EXISTS" "$PROFILE_EXISTS" << 'PYEOF'
# import sys, re

# configtx_path  = sys.argv[1]
# buyer_msp      = sys.argv[2]
# buyer_id       = sys.argv[3]
# buyer_domain   = sys.argv[4]
# crypto_dir     = sys.argv[5]
# org_exists     = sys.argv[6] == "true"
# profile_exists = sys.argv[7] == "true"

# with open(configtx_path, "r") as f:
#     content = f.read()

# if not org_exists:
#     org_block = f"""
#   - &{buyer_msp}
#     Name: {buyer_msp}
#     ID: {buyer_msp}
#     MSPDir: {crypto_dir}/peerOrganizations/{buyer_domain}/msp
#     Policies:
#       Readers:
#         Type: Signature
#         Rule: "OR('{buyer_msp}.admin', '{buyer_msp}.peer', '{buyer_msp}.client')"
#       Writers:
#         Type: Signature
#         Rule: "OR('{buyer_msp}.admin', '{buyer_msp}.client')"
#       Admins:
#         Type: Signature
#         Rule: "OR('{buyer_msp}.admin')"
#       Endorsement:
#         Type: Signature
#         Rule: "OR('{buyer_msp}.peer')"
#     AnchorPeers:
#       - Host: peer0.{buyer_domain}
#         Port: 7051

# """
#     content = re.sub(
#         r'(^Capabilities:)',
#         org_block + r'\1',
#         content, count=1, flags=re.MULTILINE
#     )
#     print(f"[OK] {buyer_msp} org inserted before Capabilities section")

# if not profile_exists:
#     profile_block = f"""
#   ch-rgl-{buyer_id}:
#     <<: *ChannelDefaults
#     Consortium: RGLConsortium
#     Application:
#       <<: *ApplicationDefaults
#       Organizations:
#         - *RGLOrg
#         - *{buyer_msp}
# """
#     content = content.rstrip() + "\n" + profile_block + "\n"
#     print(f"[OK] ch-rgl-{buyer_id} profile appended to Profiles")

# with open(configtx_path, "w") as f:
#     f.write(content)

# print("[OK] configtx.yaml updated successfully")
# PYEOF

#     local PY_EXIT=$?
#     if [ $PY_EXIT -ne 0 ]; then
#         cp "${CONFIGTX}.bak" "$CONFIGTX"
#         log_error "configtx.yaml update failed — backup restored"
#     fi

#     local VALIDATE_OUT VALIDATE_EXIT
#     VALIDATE_OUT=$(configtxgen \
#         -configPath "$ROOT_DIR/network/config" \
#         -printOrg "${BUYER_MSP}" 2>&1)
#     VALIDATE_EXIT=$?

#     if [ $VALIDATE_EXIT -ne 0 ]; then
#         cp "${CONFIGTX}.bak" "$CONFIGTX"
#         echo "────────────────────────────────────────"
#         echo "$VALIDATE_OUT"
#         echo "────────────────────────────────────────"
#         log_error "YAML invalid after update — backup restored"
#     fi

#     log_success "configtx.yaml updated and validated ✓"
# }

# # ─────────────────────────────────────────────────────────────
# # PRIVATE: System Channel mein Buyer Org add karo (Consortium)
# # ─────────────────────────────────────────────────────────────
# _add_org_to_consortium() {
#     local ROOT_DIR=$1
#     local BUYER_MSP=$2
#     local BUYER_DOMAIN=$3

#     local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
#     local ARTIFACTS_DIR="$ROOT_DIR/network/channel-artifacts"
#     local CONFIG_DIR="$ROOT_DIR/network/config"
#     local ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
#     local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"
#     local ORDERER_ADMIN_MSP="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/users/Admin@rgl-network.internal/msp"
#     local ORDERER_TLS_ROOT="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt"

#     local TMP_DIR="/tmp/rgl-consortium-${BUYER_MSP}"
#     mkdir -p "$TMP_DIR"

#     local SYS_PB="$TMP_DIR/sys-config.pb"
#     local SYS_JSON="$TMP_DIR/sys-config.json"
#     local ORG_JSON="$TMP_DIR/${BUYER_MSP}-org.json"
#     local MOD_JSON="$TMP_DIR/sys-config-modified.json"
#     local ORIG_PB="$TMP_DIR/sys-orig.pb"
#     local MOD_PB="$TMP_DIR/sys-modified.pb"
#     local DELTA_PB="$TMP_DIR/sys-delta.pb"
#     local DELTA_JSON="$TMP_DIR/sys-delta.json"
#     local ENVELOPE_JSON="$TMP_DIR/sys-envelope.json"
#     local ENVELOPE_PB="$TMP_DIR/sys-envelope.pb"

#     log_step "CONSORTIUM: Adding $BUYER_MSP to RGLConsortium"

#     local CMD_OUTPUT CMD_EXIT

#     # ── Step 1: Fetch ──────────────────────────────────────────
#     log_info "Fetching system channel config..."

#     export CORE_PEER_LOCALMSPID="OrdererMSP"
#     export CORE_PEER_MSPCONFIGPATH="$ORDERER_ADMIN_MSP"
#     export CORE_PEER_TLS_ENABLED="true"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$ORDERER_TLS_ROOT"

#     CMD_OUTPUT=$(peer channel fetch config "$SYS_PB" \
#         -o "$ORDERER_ADDRESS" \
#         -c "system-channel" \
#         --tls \
#         --cafile "$ORDERER_CA" 2>&1)
#     CMD_EXIT=$?

#     echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#     if [ $CMD_EXIT -ne 0 ] || [ ! -s "$SYS_PB" ]; then
#         echo "$CMD_OUTPUT"
#         rm -rf "$TMP_DIR"
#         log_error "System channel fetch failed (exit: $CMD_EXIT)"
#     fi
#     log_success "System channel config fetched ($(du -h "$SYS_PB" | cut -f1)) ✓"

#     # ── Step 2: Decode — stdout redirect ──────────────────────
#     log_info "Decoding config block..."

#     configtxlator proto_decode \
#         --input "$SYS_PB" \
#         --type common.Block > "$TMP_DIR/sys-block-full.json" 2>&1

#     if [ ! -s "$TMP_DIR/sys-block-full.json" ]; then
#         rm -rf "$TMP_DIR"
#         log_error "proto_decode failed — output empty"
#     fi

#     jq '.data.data[0].payload.data.config' \
#         "$TMP_DIR/sys-block-full.json" > "$SYS_JSON"

#     if [ ! -s "$SYS_JSON" ]; then
#         rm -rf "$TMP_DIR"
#         log_error "jq config extraction failed"
#     fi
#     log_success "Config decoded ($(du -h "$SYS_JSON" | cut -f1)) ✓"

#     # ── Step 3: Already in consortium? ────────────────────────
#     if jq -e \
#         ".channel_group.groups.Consortiums.groups.RGLConsortium.groups.\"$BUYER_MSP\"" \
#         "$SYS_JSON" > /dev/null 2>&1; then
#         log_success "$BUYER_MSP already in RGLConsortium — skipping"
#         rm -rf "$TMP_DIR"
#         return 0
#     fi

#     # ── Step 4: Org definition banao ──────────────────────────
#     log_info "Generating $BUYER_MSP org definition..."

#     configtxgen \
#         -configPath "$CONFIG_DIR" \
#         -printOrg "$BUYER_MSP" > "$ORG_JSON" 2>/dev/null

#     if [ ! -s "$ORG_JSON" ]; then
#         rm -rf "$TMP_DIR"
#         log_error "$BUYER_MSP org definition empty"
#     fi
#     log_success "Org definition generated ✓"

#     # ── Step 5: Inject ────────────────────────────────────────
#     log_info "Injecting $BUYER_MSP into RGLConsortium..."

#     python3 - "$SYS_JSON" "$ORG_JSON" "$MOD_JSON" "$BUYER_MSP" << 'PYEOF'
# import json, sys

# with open(sys.argv[1]) as f: config = json.load(f)
# with open(sys.argv[2]) as f: org_def = json.load(f)

# consortium = config["channel_group"]["groups"]["Consortiums"]["groups"]["RGLConsortium"]["groups"]

# if sys.argv[4] in consortium:
#     print(f"[INFO] {sys.argv[4]} already in consortium")
# else:
#     consortium[sys.argv[4]] = org_def
#     print(f"[OK] {sys.argv[4]} injected into RGLConsortium")

# with open(sys.argv[3], "w") as f: json.dump(config, f, indent=2)
# print("[OK] Modified config saved")
# PYEOF

#     if [ $? -ne 0 ] || [ ! -s "$MOD_JSON" ]; then
#         rm -rf "$TMP_DIR"
#         log_error "Python consortium inject failed"
#     fi
#     log_success "Consortium JSON updated ✓"

#     # ── Step 6: Encode — stdout redirect ──────────────────────
#     log_info "Encoding configs..."

#     configtxlator proto_encode \
#         --input "$SYS_JSON" --type common.Config > "$ORIG_PB" 2>&1
#     [ -s "$ORIG_PB" ] || { rm -rf "$TMP_DIR"; log_error "Original encode failed"; }

#     configtxlator proto_encode \
#         --input "$MOD_JSON" --type common.Config > "$MOD_PB" 2>&1
#     [ -s "$MOD_PB" ] || { rm -rf "$TMP_DIR"; log_error "Modified encode failed"; }

#     log_success "Configs encoded ✓"

#     # ── Step 7: Delta ─────────────────────────────────────────
#     log_info "Computing delta..."

#     CMD_OUTPUT=$(configtxlator compute_update \
#         --channel_id "system-channel" \
#         --original  "$ORIG_PB" \
#         --updated   "$MOD_PB" \
#         --output    "$DELTA_PB" 2>&1)
#     CMD_EXIT=$?

#     if [ $CMD_EXIT -ne 0 ] || [ ! -s "$DELTA_PB" ]; then
#         echo "$CMD_OUTPUT"
#         rm -rf "$TMP_DIR"
#         log_error "compute_update failed (exit: $CMD_EXIT)"
#     fi
#     log_success "Delta computed ✓"

#     # ── Step 8: Envelope ──────────────────────────────────────
#     log_info "Creating update envelope..."

#     configtxlator proto_decode \
#         --input "$DELTA_PB" \
#         --type common.ConfigUpdate > "$DELTA_JSON" 2>&1
#     [ -s "$DELTA_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Delta decode failed"; }

#     python3 - "$DELTA_JSON" "$ENVELOPE_JSON" "system-channel" << 'PYEOF'
# import json, sys

# with open(sys.argv[1]) as f: delta = json.load(f)

# envelope = {
#     "payload": {
#         "header": {"channel_header": {"channel_id": sys.argv[3], "type": 2}},
#         "data": {"config_update": delta}
#     }
# }

# with open(sys.argv[2], "w") as f: json.dump(envelope, f, indent=2)
# print("[OK] Envelope created")
# PYEOF

#     [ -s "$ENVELOPE_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Envelope JSON failed"; }

#     configtxlator proto_encode \
#         --input "$ENVELOPE_JSON" --type common.Envelope > "$ENVELOPE_PB" 2>&1
#     [ -s "$ENVELOPE_PB" ] || { rm -rf "$TMP_DIR"; log_error "Envelope encode failed"; }

#     log_success "Envelope ready ✓"

#     # ── Step 9: Submit ────────────────────────────────────────
#     log_info "Submitting consortium update..."

#     export CORE_PEER_LOCALMSPID="OrdererMSP"
#     export CORE_PEER_MSPCONFIGPATH="$ORDERER_ADMIN_MSP"

#     CMD_OUTPUT=$(peer channel update \
#         -o "$ORDERER_ADDRESS" \
#         -c "system-channel" \
#         -f "$ENVELOPE_PB" \
#         --tls \
#         --cafile "$ORDERER_CA" 2>&1)
#     CMD_EXIT=$?

#     echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#     if [ $CMD_EXIT -ne 0 ]; then
#         echo -e "${RED}[ERROR]${NC} Consortium update failed:"
#         echo "────────────────────────────────────────"
#         echo "$CMD_OUTPUT"
#         echo "────────────────────────────────────────"
#         rm -rf "$TMP_DIR"
#         log_error "System channel update failed (exit: $CMD_EXIT)"
#     fi

#     log_success "$BUYER_MSP added to RGLConsortium ✓"
#     rm -rf "$TMP_DIR"
# }

# # ─────────────────────────────────────────────────────────────
# # PRIVATE: Anchor peer set karo — Fabric 2.x proper way
# # ──────────────────────���──────────────────────────────────────
# _set_anchor_peer() {
#     local ROOT_DIR=$1
#     local CHANNEL_NAME=$2
#     local ORG_MSP=$3
#     local ANCHOR_HOST=$4
#     local ANCHOR_PORT=$5
#     local PEER_ADDRESS=$6
#     local PEER_TLS_CERT=$7

#     local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
#     local ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
#     local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"

#     local TMP_DIR="/tmp/rgl-anchor-${ORG_MSP}-${CHANNEL_NAME}"
#     rm -rf "$TMP_DIR"   # Fresh start — purana temp clean karo
#     mkdir -p "$TMP_DIR"

#     local CONFIG_PB="$TMP_DIR/config.pb"
#     local CONFIG_JSON="$TMP_DIR/config.json"
#     local MOD_JSON="$TMP_DIR/config-modified.json"
#     local ORIG_PB="$TMP_DIR/orig.pb"
#     local MOD_PB="$TMP_DIR/modified.pb"
#     local DELTA_PB="$TMP_DIR/delta.pb"
#     local DELTA_JSON="$TMP_DIR/delta.json"
#     local ENVELOPE_JSON="$TMP_DIR/envelope.json"
#     local ENVELOPE_PB="$TMP_DIR/envelope.pb"
#     local ALREADY_SET_FLAG="$TMP_DIR/already_set"  # ← Flag file

#     log_info "Setting anchor peer for $ORG_MSP → $ANCHOR_HOST:$ANCHOR_PORT"

#     export CORE_PEER_ADDRESS="$PEER_ADDRESS"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$PEER_TLS_CERT"

#     local CMD_OUTPUT CMD_EXIT

#     # ── Fetch ──────────────────────────────────────────────────
#     CMD_OUTPUT=$(peer channel fetch config "$CONFIG_PB" \
#         -o "$ORDERER_ADDRESS" \
#         -c "$CHANNEL_NAME" \
#         --tls \
#         --cafile "$ORDERER_CA" 2>&1)
#     CMD_EXIT=$?

#     if [ $CMD_EXIT -ne 0 ] || [ ! -s "$CONFIG_PB" ]; then
#         echo "$CMD_OUTPUT"
#         rm -rf "$TMP_DIR"
#         log_error "Config fetch failed for $ORG_MSP anchor (exit: $CMD_EXIT)"
#     fi

#     # ── Decode ─────────────────────────────────────────────────
#     configtxlator proto_decode \
#         --input "$CONFIG_PB" \
#         --type common.Block > "$TMP_DIR/block-full.json" 2>&1

#     jq '.data.data[0].payload.data.config' \
#         "$TMP_DIR/block-full.json" > "$CONFIG_JSON"

#     [ -s "$CONFIG_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Config decode failed"; }

#     # ── Anchor inject ──────────────────────────────────────────
#     # ✅ FIX: exit(2) ki jagah flag file use karo
#     # set -e se bachne ke liye sirf exit(0) ya exit(1) use karo
#     python3 - \
#         "$CONFIG_JSON" "$MOD_JSON" \
#         "$ORG_MSP" "$ANCHOR_HOST" "$ANCHOR_PORT" \
#         "$ALREADY_SET_FLAG" << 'PYEOF'
# import json, sys, os

# config_file    = sys.argv[1]
# output_file    = sys.argv[2]
# org_msp        = sys.argv[3]
# anchor_host    = sys.argv[4]
# anchor_port    = int(sys.argv[5])
# flag_file      = sys.argv[6]

# with open(config_file) as f:
#     config = json.load(f)

# app_groups = config["channel_group"]["groups"]["Application"]["groups"]

# if org_msp not in app_groups:
#     print(f"[ERROR] {org_msp} not found! Available: {list(app_groups.keys())}")
#     sys.exit(1)

# org = app_groups[org_msp]
# new_anchor = {"host": anchor_host, "port": anchor_port}

# existing = org.get("values", {}).get("AnchorPeers", {}) \
#               .get("value", {}).get("anchor_peers", [])

# # Already set hai?
# for a in existing:
#     if a["host"] == anchor_host and a["port"] == anchor_port:
#         print(f"[INFO] Anchor already set for {org_msp} — skipping")
#         # ✅ Flag file banao — exit(0) se set -e trigger nahi hoga
#         open(flag_file, 'w').close()
#         sys.exit(0)

# existing.append(new_anchor)
# org.setdefault("values", {})["AnchorPeers"] = {
#     "mod_policy": "Admins",
#     "value": {"anchor_peers": existing},
#     "version": "0"
# }

# with open(output_file, "w") as f:
#     json.dump(config, f, indent=2)

# print(f"[OK] Anchor {anchor_host}:{anchor_port} injected for {org_msp}")
# sys.exit(0)
# PYEOF

#     # ✅ FIX: Flag file check — already set tha?
#     if [ -f "$ALREADY_SET_FLAG" ]; then
#         log_success "Anchor peer already set for $ORG_MSP — no update needed ✓"
#         rm -rf "$TMP_DIR"
#         return 0
#     fi

#     # MOD_JSON exist karta hai?
#     [ -s "$MOD_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Anchor inject failed — MOD_JSON empty"; }

#     # ── Encode ─────────────────────────────────────────────────
#     configtxlator proto_encode \
#         --input "$CONFIG_JSON" --type common.Config > "$ORIG_PB" 2>&1
#     [ -s "$ORIG_PB" ] || { rm -rf "$TMP_DIR"; log_error "Original encode failed"; }

#     configtxlator proto_encode \
#         --input "$MOD_JSON" --type common.Config > "$MOD_PB" 2>&1
#     [ -s "$MOD_PB" ] || { rm -rf "$TMP_DIR"; log_error "Modified encode failed"; }

#     # ── Delta ──────────────────────────────────────────────────
#     CMD_OUTPUT=$(configtxlator compute_update \
#         --channel_id "$CHANNEL_NAME" \
#         --original   "$ORIG_PB" \
#         --updated    "$MOD_PB" \
#         --output     "$DELTA_PB" 2>&1)
#     CMD_EXIT=$?

#     if echo "$CMD_OUTPUT" | grep -q "no differences detected"; then
#         log_success "Anchor peer already set for $ORG_MSP — no update needed ✓"
#         rm -rf "$TMP_DIR"
#         return 0
#     fi

#     if [ $CMD_EXIT -ne 0 ] || [ ! -s "$DELTA_PB" ]; then
#         echo "$CMD_OUTPUT"
#         rm -rf "$TMP_DIR"
#         log_error "compute_update failed (exit: $CMD_EXIT)"
#     fi

#     # ── Envelope ───────────────────────────────────────────────
#     configtxlator proto_decode \
#         --input "$DELTA_PB" \
#         --type common.ConfigUpdate > "$DELTA_JSON" 2>&1
#     [ -s "$DELTA_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Delta decode failed"; }

#     python3 - "$DELTA_JSON" "$ENVELOPE_JSON" "$CHANNEL_NAME" << 'PYEOF'
# import json, sys

# with open(sys.argv[1]) as f:
#     delta = json.load(f)

# delta["channel_id"] = sys.argv[3]

# envelope = {
#     "payload": {
#         "header": {"channel_header": {"channel_id": sys.argv[3], "type": 2}},
#         "data": {"config_update": delta}
#     }
# }

# with open(sys.argv[2], "w") as f:
#     json.dump(envelope, f, indent=2)

# print(f"[OK] Envelope for channel: {sys.argv[3]}")
# PYEOF

#     [ -s "$ENVELOPE_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Envelope JSON failed"; }

#     configtxlator proto_encode \
#         --input "$ENVELOPE_JSON" --type common.Envelope > "$ENVELOPE_PB" 2>&1
#     [ -s "$ENVELOPE_PB" ] || { rm -rf "$TMP_DIR"; log_error "Envelope encode failed"; }

#     # ── Submit ─────────────────────────────────────────────────
#     CMD_OUTPUT=$(peer channel update \
#         -o "$ORDERER_ADDRESS" \
#         -c "$CHANNEL_NAME" \
#         -f "$ENVELOPE_PB" \
#         --tls \
#         --cafile "$ORDERER_CA" 2>&1)
#     CMD_EXIT=$?

#     echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#     if [ $CMD_EXIT -ne 0 ]; then
#         echo -e "${RED}[ERROR]${NC} Anchor update failed for $ORG_MSP!"
#         echo "────────────────────────────────────────"
#         echo "$CMD_OUTPUT"
#         echo "────────────────────────────────────────"
#         rm -rf "$TMP_DIR"
#         log_error "Anchor update failed (exit: $CMD_EXIT)"
#     fi

#     rm -rf "$TMP_DIR"
#     log_success "Anchor peer set for $ORG_MSP ✓"
# }
# # ─────────────────────────────────────────────────────────────
# # PUBLIC: Main channel setup — ek buyer ke liye poora flow
# # ─────────────────────────────────────────────────────────────
# setup_buyer_channel() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local BUYER_MSP=$3
#     local BUYER_PEER_PORT=$4    # ← directly pass karo

#     local CHANNEL_NAME="ch-rgl-${BUYER_ID}"
#     local BUYER_DOMAIN="${BUYER_ID}.internal"
#     local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
#     local ARTIFACTS_DIR="$ROOT_DIR/network/channel-artifacts"
#     local CONFIG_DIR="$ROOT_DIR/network/config"
#     local ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
#     local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"

#     log_step "CHANNEL: Setting up $CHANNEL_NAME"

#     # ── Step 0: configtx.yaml update ──────────────────────────
#     _add_buyer_org_to_configtx \
#         "$ROOT_DIR" "$BUYER_ID" "$BUYER_MSP" "$BUYER_DOMAIN"

#     # ── Step 0b: System channel consortium update ──────────────
#     _add_org_to_consortium \
#         "$ROOT_DIR" "$BUYER_MSP" "$BUYER_DOMAIN"

#     local CMD_OUTPUT
#     local CMD_EXIT_CODE

#     # ── 1. Channel tx file banao ──────────────────────────────
#     log_info "Creating channel transaction file..."

#     CMD_OUTPUT=$(configtxgen \
#         -profile "ch-rgl-${BUYER_ID}" \
#         -outputCreateChannelTx "$ARTIFACTS_DIR/${CHANNEL_NAME}.tx" \
#         -channelID "$CHANNEL_NAME" \
#         -configPath "$CONFIG_DIR" 2>&1)
#     CMD_EXIT_CODE=$?

#     echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#     if [ $CMD_EXIT_CODE -ne 0 ]; then
#         echo -e "${RED}[ERROR]${NC} configtxgen failed!"
#         echo "────────────────────────────────────────"
#         echo "$CMD_OUTPUT"
#         echo "────────────────────────────────────────"
#         log_error "Channel tx creation failed (exit: $CMD_EXIT_CODE)"
#     fi

#     [ -f "$ARTIFACTS_DIR/${CHANNEL_NAME}.tx" ] || \
#         log_error "Channel tx file missing after configtxgen"
#     log_success "Channel tx file created ✓"

#     # ── 2. Channel create ─────────────────────────────────────
#     log_info "Creating channel on orderer..."

#     export CORE_PEER_LOCALMSPID="RGLMSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#     export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#     export CORE_PEER_TLS_ENABLED="true"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#     # ✅ Already exists? skip
#     if peer channel list 2>/dev/null | grep -q "^${CHANNEL_NAME}$"; then
#         log_success "Channel $CHANNEL_NAME already exists — skipping create ✓"
#     else
#         CMD_OUTPUT=$(peer channel create \
#             -o "$ORDERER_ADDRESS" \
#             -c "$CHANNEL_NAME" \
#             -f "$ARTIFACTS_DIR/${CHANNEL_NAME}.tx" \
#             --outputBlock "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" \
#             --tls \
#             --cafile "$ORDERER_CA" 2>&1)
#         CMD_EXIT_CODE=$?

#         echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#         if [ $CMD_EXIT_CODE -ne 0 ]; then
#             echo -e "${RED}[ERROR]${NC} peer channel create failed!"
#             echo "────────────────────────────────────────"
#             echo "$CMD_OUTPUT"
#             echo "────────────────────────────────────────"
#             log_error "Channel creation failed (exit: $CMD_EXIT_CODE)"
#         fi
#         log_success "Channel $CHANNEL_NAME created ✓"
#     fi

#     # ── 3. RGL Peer join ──────────────────────────────────────
#     log_info "RGL peer joining channel..."

#     export CORE_PEER_LOCALMSPID="RGLMSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#     export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#     # ✅ RGL context mein check karo
#     if peer channel list 2>/dev/null | grep -q "^${CHANNEL_NAME}$"; then
#         log_success "RGL peer already joined $CHANNEL_NAME — skipping ✓"
#     else
#         CMD_OUTPUT=$(peer channel join \
#             -b "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" 2>&1)
#         CMD_EXIT_CODE=$?

#         echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#         if [ $CMD_EXIT_CODE -ne 0 ]; then
#             echo -e "${RED}[ERROR]${NC} RGL peer join failed!"
#             echo "────────────────────────────────────────"
#             echo "$CMD_OUTPUT"
#             echo "────────────────────────────────────────"
#             log_error "RGL peer join failed (exit: $CMD_EXIT_CODE)"
#         fi
#         log_success "RGL peer joined $CHANNEL_NAME ✓"
#     fi

#     # ── 4. Buyer Peer join ────────────────────────────────────
#     log_info "Buyer peer joining channel..."
# # Port directly aa raha hai parameter se — no auto-detect needed
#     log_info "Buyer peer port: $BUYER_PEER_PORT"

#     # ✅ Buyer context set karo PEHLE — phir check karo
#     export CORE_PEER_LOCALMSPID="${BUYER_MSP}"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/Admin@${BUYER_DOMAIN}/msp"
#     export CORE_PEER_ADDRESS="peer0.${BUYER_DOMAIN}:7051"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"

#     # ✅ Buyer context mein channel list check
#     if peer channel list 2>/dev/null | grep -q "^${CHANNEL_NAME}$"; then
#         log_success "Buyer peer already joined $CHANNEL_NAME — skipping ✓"
#     else
#         # Block file nahi? Fetch karo
#         if [ ! -f "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" ]; then
#             log_info "Block file missing — fetching from orderer..."

#             local SAVED_MSP SAVED_MSPPATH SAVED_ADDR SAVED_TLS
#             SAVED_MSP="$CORE_PEER_LOCALMSPID"
#             SAVED_MSPPATH="$CORE_PEER_MSPCONFIGPATH"
#             SAVED_ADDR="$CORE_PEER_ADDRESS"
#             SAVED_TLS="$CORE_PEER_TLS_ROOTCERT_FILE"

#             export CORE_PEER_LOCALMSPID="RGLMSP"
#             export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#             export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#             export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#             peer channel fetch 0 "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" \
#                 -o "$ORDERER_ADDRESS" \
#                 -c "$CHANNEL_NAME" \
#                 --tls \
#                 --cafile "$ORDERER_CA" 2>&1 | grep -E "INFO|WARN" || true

#             export CORE_PEER_LOCALMSPID="$SAVED_MSP"
#             export CORE_PEER_MSPCONFIGPATH="$SAVED_MSPPATH"
#             export CORE_PEER_ADDRESS="$SAVED_ADDR"
#             export CORE_PEER_TLS_ROOTCERT_FILE="$SAVED_TLS"
#         fi

#         CMD_OUTPUT=$(peer channel join \
#             -b "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" 2>&1)
#         CMD_EXIT_CODE=$?

#         echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

#         if [ $CMD_EXIT_CODE -ne 0 ]; then
#             echo -e "${RED}[ERROR]${NC} Buyer peer join failed!"
#             echo "────────────────────────────────────────"
#             echo "$CMD_OUTPUT"
#             echo "────────────────────────────────────────"
#             log_error "Buyer peer join failed (exit: $CMD_EXIT_CODE)"
#         fi
#         log_success "Buyer peer joined $CHANNEL_NAME ✓"
#     fi

#     # ── 5. RGL Anchor Peer ────────────────────────────────────
#     log_info "Setting RGL anchor peer..."
#     export CORE_PEER_LOCALMSPID="RGLMSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#     export CORE_PEER_TLS_ENABLED="true"

#     _set_anchor_peer \
#         "$ROOT_DIR" \
#         "$CHANNEL_NAME" \
#         "RGLMSP" \
#         "peer0.rgl.internal" \
#         "7051" \
#         "peer0.rgl.internal:7051" \
#         "$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#     log_success "RGL anchor peer set ✓"

#     # ── 6. Buyer Anchor Peer ──────────────────────────────────
#     log_info "Setting Buyer anchor peer..."
#     export CORE_PEER_LOCALMSPID="${BUYER_MSP}"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/Admin@${BUYER_DOMAIN}/msp"
#     export CORE_PEER_TLS_ENABLED="true"

#     _set_anchor_peer \
#         "$ROOT_DIR" \
#         "$CHANNEL_NAME" \
#         "${BUYER_MSP}" \
#         "peer0.${BUYER_DOMAIN}" \
#         "7051" \
#         "peer0.${BUYER_DOMAIN}:${BUYER_PEER_PORT}" \
#         "$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"

#     log_success "Buyer anchor peer set ✓"

#     # ── 7. Final Verify ───────────────────────────────────────
#     export CORE_PEER_LOCALMSPID="RGLMSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#     export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#     local HEIGHT
#     HEIGHT=$(peer channel getinfo -c "$CHANNEL_NAME" 2>/dev/null | \
#         grep -o '"height":[0-9]*' | cut -d: -f2 || echo "?")

#     log_success "Channel $CHANNEL_NAME ready — block height: $HEIGHT ✓"
# }


#!/bin/bash
# =====================================================
# RGL Fabric Network — Channel Operations for Buyer
# All fixes included:
#   ✅ configtx.yaml Python se update (sahi jagah)
#   ✅ System channel consortium update
#   ✅ configtxlator stdout redirect fix
#   ✅ Buyer peer port auto-detect (printf fix)
#   ✅ Anchor peer — Fabric 2.x proper way
#   ✅ Idempotent — already exists? skip karo
#   ✅ Buyer join check — buyer context mein
# =====================================================

source "$(dirname "${BASH_SOURCE[0]}")/utils.sh"

# ─────────────────────────────────────────────────────────────
# PRIVATE: Buyer peer ka actual host port detect karo
# ─────────────────────────────────────────────────────────────
_get_buyer_peer_port() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local BUYER_DOMAIN="${BUYER_ID}.internal"
    local PORT=""

    # Method 1: buyers.json se
    PORT=$(get_buyer_info "$ROOT_DIR" "$BUYER_ID" "peerPort" 2>/dev/null)

    # Method 2: docker port se — head -1 se sirf pehli line lo
    if [ -z "$PORT" ] || [ "$PORT" = "null" ]; then
        PORT=$(docker port "peer0.${BUYER_DOMAIN}" 7051 2>/dev/null | \
            head -1 | \
            grep -oE '[0-9]+$')
    fi

    # Method 3: docker inspect se
    if [ -z "$PORT" ]; then
        PORT=$(docker inspect "peer0.${BUYER_DOMAIN}" 2>/dev/null | \
            python3 -c "
import json,sys
data=json.load(sys.stdin)
ports=data[0]['NetworkSettings']['Ports'].get('7051/tcp',[])
print(ports[0]['HostPort'] if ports else '')
" 2>/dev/null)
    fi

    # Newline strip karo — tr use karo
    PORT=$(printf '%s' "${PORT:-9051}" | tr -d '[:space:]')

    printf '%s' "$PORT"
}

# ─────────────────────────────────────────────────────────────
# PRIVATE: configtx.yaml mein Buyer Org + Profile add karo
# ─────────────────────────────────────────────────────────────
_add_buyer_org_to_configtx() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local BUYER_MSP=$3
    local BUYER_DOMAIN=$4
    local CONFIGTX="$ROOT_DIR/network/config/configtx.yaml"
    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"

    cp "$CONFIGTX" "${CONFIGTX}.bak"
    log_info "configtx.yaml backup created ✓"

    local ORG_EXISTS=false
    local PROFILE_EXISTS=false

    grep -q "Name: ${BUYER_MSP}$" "$CONFIGTX" 2>/dev/null    && ORG_EXISTS=true
    grep -q "^  ch-rgl-${BUYER_ID}:" "$CONFIGTX" 2>/dev/null && PROFILE_EXISTS=true

    if $ORG_EXISTS && $PROFILE_EXISTS; then
        log_info "$BUYER_MSP already in configtx.yaml — skipping"
        return 0
    fi

    python3 - "$CONFIGTX" "$BUYER_MSP" "$BUYER_ID" "$BUYER_DOMAIN" "$CRYPTO_DIR" \
        "$ORG_EXISTS" "$PROFILE_EXISTS" << 'PYEOF'
import sys, re

configtx_path  = sys.argv[1]
buyer_msp      = sys.argv[2]
buyer_id       = sys.argv[3]
buyer_domain   = sys.argv[4]
crypto_dir     = sys.argv[5]
org_exists     = sys.argv[6] == "true"
profile_exists = sys.argv[7] == "true"

with open(configtx_path, "r") as f:
    content = f.read()

if not org_exists:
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
    print(f"[OK] {buyer_msp} org inserted before Capabilities section")

if not profile_exists:
    profile_block = f"""
  ch-rgl-{buyer_id}:
    <<: *ChannelDefaults
    Orderer:
      <<: *OrdererDefaults
      Organizations:
        - *OrdererOrg
    Consortium: RGLConsortium
    Application:
      <<: *ApplicationDefaults
      Organizations:
        - *RGLOrg
        - *{buyer_msp}
"""
    content = content.rstrip() + "\n" + profile_block + "\n"
    print(f"[OK] ch-rgl-{buyer_id} profile appended to Profiles")

with open(configtx_path, "w") as f:
    f.write(content)

print("[OK] configtx.yaml updated successfully")
PYEOF

    local PY_EXIT=$?
    if [ $PY_EXIT -ne 0 ]; then
        cp "${CONFIGTX}.bak" "$CONFIGTX"
        log_error "configtx.yaml update failed — backup restored"
    fi

    local VALIDATE_OUT VALIDATE_EXIT
    VALIDATE_OUT=$(configtxgen \
        -configPath "$ROOT_DIR/network/config" \
        -printOrg "${BUYER_MSP}" 2>&1)
    VALIDATE_EXIT=$?

    if [ $VALIDATE_EXIT -ne 0 ]; then
        cp "${CONFIGTX}.bak" "$CONFIGTX"
        echo "────────────────────────────────────────"
        echo "$VALIDATE_OUT"
        echo "────────────────────────────────────────"
        log_error "YAML invalid after update — backup restored"
    fi

    log_success "configtx.yaml updated and validated ✓"
}

# ─────────────────────────────────────────────────────────────
# PRIVATE: System Channel mein Buyer Org add karo (Consortium)
# ─────────────────────────────────────────────────────────────
_add_org_to_consortium() {
    local ROOT_DIR=$1
    local BUYER_MSP=$2
    local BUYER_DOMAIN=$3

    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    local ARTIFACTS_DIR="$ROOT_DIR/network/channel-artifacts"
    local CONFIG_DIR="$ROOT_DIR/network/config"
    local ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
    local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"
    local ORDERER_ADMIN_MSP="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/users/Admin@rgl-network.internal/msp"
    local ORDERER_TLS_ROOT="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt"

    local TMP_DIR="/tmp/rgl-consortium-${BUYER_MSP}"
    mkdir -p "$TMP_DIR"

    local SYS_PB="$TMP_DIR/sys-config.pb"
    local SYS_JSON="$TMP_DIR/sys-config.json"
    local ORG_JSON="$TMP_DIR/${BUYER_MSP}-org.json"
    local MOD_JSON="$TMP_DIR/sys-config-modified.json"
    local ORIG_PB="$TMP_DIR/sys-orig.pb"
    local MOD_PB="$TMP_DIR/sys-modified.pb"
    local DELTA_PB="$TMP_DIR/sys-delta.pb"
    local DELTA_JSON="$TMP_DIR/sys-delta.json"
    local ENVELOPE_JSON="$TMP_DIR/sys-envelope.json"
    local ENVELOPE_PB="$TMP_DIR/sys-envelope.pb"

    log_step "CONSORTIUM: Adding $BUYER_MSP to RGLConsortium"

    local CMD_OUTPUT CMD_EXIT

    # ── Step 1: Fetch ──────────────────────────────────────────
    log_info "Fetching system channel config..."

    export CORE_PEER_LOCALMSPID="OrdererMSP"
    export CORE_PEER_MSPCONFIGPATH="$ORDERER_ADMIN_MSP"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$ORDERER_TLS_ROOT"

    CMD_OUTPUT=$(peer channel fetch config "$SYS_PB" \
        -o "$ORDERER_ADDRESS" \
        -c "system-channel" \
        --tls \
        --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

    if [ $CMD_EXIT -ne 0 ] || [ ! -s "$SYS_PB" ]; then
        echo "$CMD_OUTPUT"
        rm -rf "$TMP_DIR"
        log_error "System channel fetch failed (exit: $CMD_EXIT)"
    fi
    log_success "System channel config fetched ($(du -h "$SYS_PB" | cut -f1)) ✓"

    # ── Step 2: Decode — stdout redirect ──────────────────────
    log_info "Decoding config block..."

    configtxlator proto_decode \
        --input "$SYS_PB" \
        --type common.Block > "$TMP_DIR/sys-block-full.json" 2>&1

    if [ ! -s "$TMP_DIR/sys-block-full.json" ]; then
        rm -rf "$TMP_DIR"
        log_error "proto_decode failed — output empty"
    fi

    jq '.data.data[0].payload.data.config' \
        "$TMP_DIR/sys-block-full.json" > "$SYS_JSON"

    if [ ! -s "$SYS_JSON" ]; then
        rm -rf "$TMP_DIR"
        log_error "jq config extraction failed"
    fi
    log_success "Config decoded ($(du -h "$SYS_JSON" | cut -f1)) ✓"

    # ── Step 3: Already in consortium? ────────────────────────
    if jq -e \
        ".channel_group.groups.Consortiums.groups.RGLConsortium.groups.\"$BUYER_MSP\"" \
        "$SYS_JSON" > /dev/null 2>&1; then
        log_success "$BUYER_MSP already in RGLConsortium — skipping"
        rm -rf "$TMP_DIR"
        return 0
    fi

    # ── Step 4: Org definition banao ──────────────────────────
    log_info "Generating $BUYER_MSP org definition..."

    configtxgen \
        -configPath "$CONFIG_DIR" \
        -printOrg "$BUYER_MSP" > "$ORG_JSON" 2>/dev/null

    if [ ! -s "$ORG_JSON" ]; then
        rm -rf "$TMP_DIR"
        log_error "$BUYER_MSP org definition empty"
    fi
    log_success "Org definition generated ✓"

    # ── Step 5: Inject ────────────────────────────────────────
    log_info "Injecting $BUYER_MSP into RGLConsortium..."

    python3 - "$SYS_JSON" "$ORG_JSON" "$MOD_JSON" "$BUYER_MSP" << 'PYEOF'
import json, sys

with open(sys.argv[1]) as f: config = json.load(f)
with open(sys.argv[2]) as f: org_def = json.load(f)

consortium = config["channel_group"]["groups"]["Consortiums"]["groups"]["RGLConsortium"]["groups"]

if sys.argv[4] in consortium:
    print(f"[INFO] {sys.argv[4]} already in consortium")
else:
    consortium[sys.argv[4]] = org_def
    print(f"[OK] {sys.argv[4]} injected into RGLConsortium")

with open(sys.argv[3], "w") as f: json.dump(config, f, indent=2)
print("[OK] Modified config saved")
PYEOF

    if [ $? -ne 0 ] || [ ! -s "$MOD_JSON" ]; then
        rm -rf "$TMP_DIR"
        log_error "Python consortium inject failed"
    fi
    log_success "Consortium JSON updated ✓"

    # ── Step 6: Encode — stdout redirect ──────────────────────
    log_info "Encoding configs..."

    configtxlator proto_encode \
        --input "$SYS_JSON" --type common.Config > "$ORIG_PB" 2>&1
    [ -s "$ORIG_PB" ] || { rm -rf "$TMP_DIR"; log_error "Original encode failed"; }

    configtxlator proto_encode \
        --input "$MOD_JSON" --type common.Config > "$MOD_PB" 2>&1
    [ -s "$MOD_PB" ] || { rm -rf "$TMP_DIR"; log_error "Modified encode failed"; }

    log_success "Configs encoded ✓"

    # ── Step 7: Delta ─────────────────────────────────────────
    log_info "Computing delta..."

    CMD_OUTPUT=$(configtxlator compute_update \
        --channel_id "system-channel" \
        --original  "$ORIG_PB" \
        --updated   "$MOD_PB" \
        --output    "$DELTA_PB" 2>&1)
    CMD_EXIT=$?

    if [ $CMD_EXIT -ne 0 ] || [ ! -s "$DELTA_PB" ]; then
        echo "$CMD_OUTPUT"
        rm -rf "$TMP_DIR"
        log_error "compute_update failed (exit: $CMD_EXIT)"
    fi
    log_success "Delta computed ✓"

    # ── Step 8: Envelope ──────────────────────────────────────
    log_info "Creating update envelope..."

    configtxlator proto_decode \
        --input "$DELTA_PB" \
        --type common.ConfigUpdate > "$DELTA_JSON" 2>&1
    [ -s "$DELTA_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Delta decode failed"; }

    python3 - "$DELTA_JSON" "$ENVELOPE_JSON" "system-channel" << 'PYEOF'
import json, sys

with open(sys.argv[1]) as f: delta = json.load(f)

envelope = {
    "payload": {
        "header": {"channel_header": {"channel_id": sys.argv[3], "type": 2}},
        "data": {"config_update": delta}
    }
}

with open(sys.argv[2], "w") as f: json.dump(envelope, f, indent=2)
print("[OK] Envelope created")
PYEOF

    [ -s "$ENVELOPE_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Envelope JSON failed"; }

    configtxlator proto_encode \
        --input "$ENVELOPE_JSON" --type common.Envelope > "$ENVELOPE_PB" 2>&1
    [ -s "$ENVELOPE_PB" ] || { rm -rf "$TMP_DIR"; log_error "Envelope encode failed"; }

    log_success "Envelope ready ✓"

    # ── Step 9: Submit ────────────────────────────────────────
    log_info "Submitting consortium update..."

    export CORE_PEER_LOCALMSPID="OrdererMSP"
    export CORE_PEER_MSPCONFIGPATH="$ORDERER_ADMIN_MSP"

    CMD_OUTPUT=$(peer channel update \
        -o "$ORDERER_ADDRESS" \
        -c "system-channel" \
        -f "$ENVELOPE_PB" \
        --tls \
        --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

    if [ $CMD_EXIT -ne 0 ]; then
        echo -e "${RED}[ERROR]${NC} Consortium update failed:"
        echo "────────────────────────────────────────"
        echo "$CMD_OUTPUT"
        echo "────────────────────────────────────────"
        rm -rf "$TMP_DIR"
        log_error "System channel update failed (exit: $CMD_EXIT)"
    fi

    log_success "$BUYER_MSP added to RGLConsortium ✓"
    rm -rf "$TMP_DIR"
}

# ─────────────────────────────────────────────────────────────
# PRIVATE: Channel config mein Buyer TLS certs fix karo
#   - tls_root_certs    → msp/cacerts/ca-cert.pem (root CA)
#   - tls_intermediate_certs → tls/ca.crt (intermediate CA, if present)
# ─────────────────────────────────────────────────────────────
_fix_tls_certs_in_channel() {
    local ROOT_DIR=$1
    local CHANNEL_NAME=$2
    local BUYER_MSP=$3
    local BUYER_DOMAIN=$4

    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    local ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
    local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt"

    local TMP_DIR="/tmp/rgl-tls-fix-${BUYER_MSP}-${CHANNEL_NAME}"
    rm -rf "$TMP_DIR"
    mkdir -p "$TMP_DIR"

    local CONFIG_PB="$TMP_DIR/config.pb"
    local CONFIG_JSON="$TMP_DIR/config.json"
    local MOD_JSON="$TMP_DIR/config-modified.json"
    local ORIG_PB="$TMP_DIR/orig.pb"
    local MOD_PB="$TMP_DIR/modified.pb"
    local DELTA_PB="$TMP_DIR/delta.pb"
    local DELTA_JSON="$TMP_DIR/delta.json"
    local ENVELOPE_JSON="$TMP_DIR/envelope.json"
    local ENVELOPE_PB="$TMP_DIR/envelope.pb"

    log_step "TLS-FIX: Setting tls_root_certs + tls_intermediate_certs for $BUYER_MSP in $CHANNEL_NAME"

    # ── RGL admin context set karo ─────────────────────────────
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    local CMD_OUTPUT CMD_EXIT

    # ── Step 1: Fetch current config ──────────────────────────
    log_info "Fetching channel config..."
    CMD_OUTPUT=$(peer channel fetch config "$CONFIG_PB" \
        -o "$ORDERER_ADDRESS" \
        -c "$CHANNEL_NAME" \
        --tls \
        --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    if [ $CMD_EXIT -ne 0 ] || [ ! -s "$CONFIG_PB" ]; then
        echo "$CMD_OUTPUT"
        rm -rf "$TMP_DIR"
        log_error "Config fetch failed for TLS fix (exit: $CMD_EXIT)"
    fi

    # ── Step 2: Decode ────────────────────────────────────────
    configtxlator proto_decode \
        --input "$CONFIG_PB" \
        --type common.Block > "$TMP_DIR/block-full.json" 2>&1

    jq '.data.data[0].payload.data.config' \
        "$TMP_DIR/block-full.json" > "$CONFIG_JSON"

    [ -s "$CONFIG_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Config decode failed in TLS fix"; }

    # ── Step 3: TLS cert paths detect karo ───────────────────
    local TLS_CA_FILE="$CRYPTO_DIR/peerOrganizations/$BUYER_DOMAIN/peers/peer0.$BUYER_DOMAIN/tls/ca.crt"
    local ROOT_CA_FILE="$CRYPTO_DIR/peerOrganizations/$BUYER_DOMAIN/msp/cacerts/ca-cert.pem"

    [ -f "$TLS_CA_FILE" ]  || { rm -rf "$TMP_DIR"; log_error "TLS CA cert not found: $TLS_CA_FILE"; }
    [ -f "$ROOT_CA_FILE" ] || { rm -rf "$TMP_DIR"; log_error "Root CA cert not found: $ROOT_CA_FILE"; }

    # ── Step 4: Check karo intermediate CA hai ya root CA hi hai
    local TLS_ISSUER TLS_SUBJECT
    TLS_ISSUER=$(openssl x509 -in "$TLS_CA_FILE" -noout -issuer 2>/dev/null | sed 's/issuer=//')
    TLS_SUBJECT=$(openssl x509 -in "$TLS_CA_FILE" -noout -subject 2>/dev/null | sed 's/subject=//')

    local TLS_ROOT_B64 TLS_INTERCA_B64

    if [ "$TLS_ISSUER" = "$TLS_SUBJECT" ]; then
        # Self-signed = Root CA — sirf tls_root_certs mein daalo
        log_info "TLS CA is self-signed root — setting tls_root_certs only"
        TLS_ROOT_B64=$(base64 -w 0 < "$TLS_CA_FILE")

        jq --arg root "$TLS_ROOT_B64" \
           --arg msp "$BUYER_MSP" \
           '.channel_group.groups.Application.groups[$msp].values.MSP.value.config.tls_root_certs = [$root] |
            .channel_group.groups.Application.groups[$msp].values.MSP.value.config.tls_intermediate_certs = []' \
           "$CONFIG_JSON" > "$MOD_JSON"
    else
        # Intermediate CA — root aur intermediate dono daalo
        log_info "TLS CA is intermediate — setting tls_root_certs + tls_intermediate_certs"
        TLS_ROOT_B64=$(base64 -w 0 < "$ROOT_CA_FILE")
        TLS_INTERCA_B64=$(base64 -w 0 < "$TLS_CA_FILE")

        jq --arg root "$TLS_ROOT_B64" \
           --arg interca "$TLS_INTERCA_B64" \
           --arg msp "$BUYER_MSP" \
           '.channel_group.groups.Application.groups[$msp].values.MSP.value.config.tls_root_certs = [$root] |
            .channel_group.groups.Application.groups[$msp].values.MSP.value.config.tls_intermediate_certs = [$interca]' \
           "$CONFIG_JSON" > "$MOD_JSON"
    fi

    [ -s "$MOD_JSON" ] || { rm -rf "$TMP_DIR"; log_error "TLS cert inject failed — MOD_JSON empty"; }

    # ── Step 5: Encode ────────────────────────────────────────
    configtxlator proto_encode \
        --input "$CONFIG_JSON" --type common.Config > "$ORIG_PB" 2>&1
    [ -s "$ORIG_PB" ] || { rm -rf "$TMP_DIR"; log_error "Original encode failed in TLS fix"; }

    configtxlator proto_encode \
        --input "$MOD_JSON" --type common.Config > "$MOD_PB" 2>&1
    [ -s "$MOD_PB" ] || { rm -rf "$TMP_DIR"; log_error "Modified encode failed in TLS fix"; }

    # ── Step 6: Delta ─────────────────────────────────────────
    CMD_OUTPUT=$(configtxlator compute_update \
        --channel_id "$CHANNEL_NAME" \
        --original   "$ORIG_PB" \
        --updated    "$MOD_PB" \
        --output     "$DELTA_PB" 2>&1)
    CMD_EXIT=$?

    if echo "$CMD_OUTPUT" | grep -q "no differences detected"; then
        log_success "TLS certs already correct for $BUYER_MSP — no update needed ✓"
        rm -rf "$TMP_DIR"
        return 0
    fi

    if [ $CMD_EXIT -ne 0 ] || [ ! -s "$DELTA_PB" ]; then
        echo "$CMD_OUTPUT"
        rm -rf "$TMP_DIR"
        log_error "compute_update failed in TLS fix (exit: $CMD_EXIT)"
    fi

    # ── Step 7: Envelope ──────────────────────────────────────
    configtxlator proto_decode \
        --input "$DELTA_PB" \
        --type common.ConfigUpdate > "$DELTA_JSON" 2>&1
    [ -s "$DELTA_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Delta decode failed in TLS fix"; }

    python3 - "$DELTA_JSON" "$ENVELOPE_JSON" "$CHANNEL_NAME" << 'PYEOF'
import json, sys

with open(sys.argv[1]) as f:
    delta = json.load(f)

envelope = {
    "payload": {
        "header": {"channel_header": {"channel_id": sys.argv[3], "type": 2}},
        "data": {"config_update": delta}
    }
}

with open(sys.argv[2], "w") as f:
    json.dump(envelope, f, indent=2)

print(f"[OK] TLS fix envelope for: {sys.argv[3]}")
PYEOF

    [ -s "$ENVELOPE_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Envelope JSON failed in TLS fix"; }

    configtxlator proto_encode \
        --input "$ENVELOPE_JSON" --type common.Envelope > "$ENVELOPE_PB" 2>&1
    [ -s "$ENVELOPE_PB" ] || { rm -rf "$TMP_DIR"; log_error "Envelope encode failed in TLS fix"; }

    # ── Step 8: Sign — RGL admin ──────────────────────────────
    peer channel signconfigtx -f "$ENVELOPE_PB"
    # ── Step 9: Sign — Buyer admin ────────────────────────────
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/$BUYER_DOMAIN/users/Admin@$BUYER_DOMAIN/msp"
    export CORE_PEER_LOCALMSPID="$BUYER_MSP"
    export CORE_PEER_ADDRESS="peer0.${BUYER_DOMAIN}:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"
    peer channel signconfigtx -f "$ENVELOPE_PB"

    # ── Step 10: Submit ───────────────────────────────────────
    # Reset to RGL context for submit
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"

    CMD_OUTPUT=$(peer channel update \
        -f "$ENVELOPE_PB" \
        -c "$CHANNEL_NAME" \
        -o "$ORDERER_ADDRESS" \
        --tls \
        --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

    if [ $CMD_EXIT -ne 0 ]; then
        echo "────────────────────────────────────────"
        echo "$CMD_OUTPUT"
        echo "────────────────────────────────────────"
        rm -rf "$TMP_DIR"
        log_error "TLS cert channel update failed (exit: $CMD_EXIT)"
    fi

    rm -rf "$TMP_DIR"
    log_success "TLS certs fixed in channel config for $BUYER_MSP ✓"
}

# ─────────────────────────────────────────────────────────────
# PRIVATE: Anchor peer set karo — Fabric 2.x proper way
# ───────────────────────────────────────────────────────────────
_set_anchor_peer() {
    local ROOT_DIR=$1
    local CHANNEL_NAME=$2
    local ORG_MSP=$3
    local ANCHOR_HOST=$4
    local ANCHOR_PORT=$5
    local PEER_ADDRESS=$6
    local PEER_TLS_CERT=$7

    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    local ORDERER_ADDRESS="orderer0.rgl-network.internal:7050"
    local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem"

    local TMP_DIR="/tmp/rgl-anchor-${ORG_MSP}-${CHANNEL_NAME}"
    rm -rf "$TMP_DIR"   # Fresh start — purana temp clean karo
    mkdir -p "$TMP_DIR"

    local CONFIG_PB="$TMP_DIR/config.pb"
    local CONFIG_JSON="$TMP_DIR/config.json"
    local MOD_JSON="$TMP_DIR/config-modified.json"
    local ORIG_PB="$TMP_DIR/orig.pb"
    local MOD_PB="$TMP_DIR/modified.pb"
    local DELTA_PB="$TMP_DIR/delta.pb"
    local DELTA_JSON="$TMP_DIR/delta.json"
    local ENVELOPE_JSON="$TMP_DIR/envelope.json"
    local ENVELOPE_PB="$TMP_DIR/envelope.pb"
    local ALREADY_SET_FLAG="$TMP_DIR/already_set"  # ← Flag file

    log_info "Setting anchor peer for $ORG_MSP → $ANCHOR_HOST:$ANCHOR_PORT"

    export CORE_PEER_ADDRESS="$PEER_ADDRESS"
    export CORE_PEER_TLS_ROOTCERT_FILE="$PEER_TLS_CERT"

    local CMD_OUTPUT CMD_EXIT

    # ── Fetch ──────────────────────────────────────────────────
    CMD_OUTPUT=$(peer channel fetch config "$CONFIG_PB" \
        -o "$ORDERER_ADDRESS" \
        -c "$CHANNEL_NAME" \
        --tls \
        --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    if [ $CMD_EXIT -ne 0 ] || [ ! -s "$CONFIG_PB" ]; then
        echo "$CMD_OUTPUT"
        rm -rf "$TMP_DIR"
        log_error "Config fetch failed for $ORG_MSP anchor (exit: $CMD_EXIT)"
    fi

    # ── Decode ─────────────────────────────────────────────────
    configtxlator proto_decode \
        --input "$CONFIG_PB" \
        --type common.Block > "$TMP_DIR/block-full.json" 2>&1

    jq '.data.data[0].payload.data.config' \
        "$TMP_DIR/block-full.json" > "$CONFIG_JSON"

    [ -s "$CONFIG_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Config decode failed"; }

    # ── Anchor inject ──────────────────────────────────────────
    # ✅ FIX: exit(2) ki jagah flag file use karo
    # set -e se bachne ke liye sirf exit(0) ya exit(1) use karo
    python3 - \
        "$CONFIG_JSON" "$MOD_JSON" \
        "$ORG_MSP" "$ANCHOR_HOST" "$ANCHOR_PORT" \
        "$ALREADY_SET_FLAG" << 'PYEOF'
import json, sys, os

config_file    = sys.argv[1]
output_file    = sys.argv[2]
org_msp        = sys.argv[3]
anchor_host    = sys.argv[4]
anchor_port    = int(sys.argv[5])
flag_file      = sys.argv[6]

with open(config_file) as f:
    config = json.load(f)

app_groups = config["channel_group"]["groups"]["Application"]["groups"]

if org_msp not in app_groups:
    print(f"[ERROR] {org_msp} not found! Available: {list(app_groups.keys())}")
    sys.exit(1)

org = app_groups[org_msp]
new_anchor = {"host": anchor_host, "port": anchor_port}

existing = org.get("values", {}).get("AnchorPeers", {}) \
              .get("value", {}).get("anchor_peers", [])

# Already set hai?
for a in existing:
    if a["host"] == anchor_host and a["port"] == anchor_port:
        print(f"[INFO] Anchor already set for {org_msp} — skipping")
        # ✅ Flag file banao — exit(0) se set -e trigger nahi hoga
        open(flag_file, 'w').close()
        sys.exit(0)

existing.append(new_anchor)
org.setdefault("values", {})["AnchorPeers"] = {
    "mod_policy": "Admins",
    "value": {"anchor_peers": existing},
    "version": "0"
}

with open(output_file, "w") as f:
    json.dump(config, f, indent=2)

print(f"[OK] Anchor {anchor_host}:{anchor_port} injected for {org_msp}")
sys.exit(0)
PYEOF

    # ✅ FIX: Flag file check — already set tha?
    if [ -f "$ALREADY_SET_FLAG" ]; then
        log_success "Anchor peer already set for $ORG_MSP — no update needed ✓"
        rm -rf "$TMP_DIR"
        return 0
    fi

    # MOD_JSON exist karta hai?
    [ -s "$MOD_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Anchor inject failed — MOD_JSON empty"; }

    # ── Encode ─────────────────────────────────────────────────
    configtxlator proto_encode \
        --input "$CONFIG_JSON" --type common.Config > "$ORIG_PB" 2>&1
    [ -s "$ORIG_PB" ] || { rm -rf "$TMP_DIR"; log_error "Original encode failed"; }

    configtxlator proto_encode \
        --input "$MOD_JSON" --type common.Config > "$MOD_PB" 2>&1
    [ -s "$MOD_PB" ] || { rm -rf "$TMP_DIR"; log_error "Modified encode failed"; }

    # ── Delta ──────────────────────────────────────────────────
    CMD_OUTPUT=$(configtxlator compute_update \
        --channel_id "$CHANNEL_NAME" \
        --original   "$ORIG_PB" \
        --updated    "$MOD_PB" \
        --output     "$DELTA_PB" 2>&1)
    CMD_EXIT=$?

    if echo "$CMD_OUTPUT" | grep -q "no differences detected"; then
        log_success "Anchor peer already set for $ORG_MSP — no update needed ✓"
        rm -rf "$TMP_DIR"
        return 0
    fi

    if [ $CMD_EXIT -ne 0 ] || [ ! -s "$DELTA_PB" ]; then
        echo "$CMD_OUTPUT"
        rm -rf "$TMP_DIR"
        log_error "compute_update failed (exit: $CMD_EXIT)"
    fi

    # ── Envelope ───────────────────────────────────────────────
    configtxlator proto_decode \
        --input "$DELTA_PB" \
        --type common.ConfigUpdate > "$DELTA_JSON" 2>&1
    [ -s "$DELTA_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Delta decode failed"; }

    python3 - "$DELTA_JSON" "$ENVELOPE_JSON" "$CHANNEL_NAME" << 'PYEOF'
import json, sys

with open(sys.argv[1]) as f:
    delta = json.load(f)

delta["channel_id"] = sys.argv[3]

envelope = {
    "payload": {
        "header": {"channel_header": {"channel_id": sys.argv[3], "type": 2}},
        "data": {"config_update": delta}
    }
}

with open(sys.argv[2], "w") as f:
    json.dump(envelope, f, indent=2)

print(f"[OK] Envelope for channel: {sys.argv[3]}")
PYEOF

    [ -s "$ENVELOPE_JSON" ] || { rm -rf "$TMP_DIR"; log_error "Envelope JSON failed"; }

    configtxlator proto_encode \
        --input "$ENVELOPE_JSON" --type common.Envelope > "$ENVELOPE_PB" 2>&1
    [ -s "$ENVELOPE_PB" ] || { rm -rf "$TMP_DIR"; log_error "Envelope encode failed"; }

    # ── Submit ─────────────────────────────────────────────────
    CMD_OUTPUT=$(peer channel update \
        -o "$ORDERER_ADDRESS" \
        -c "$CHANNEL_NAME" \
        -f "$ENVELOPE_PB" \
        --tls \
        --cafile "$ORDERER_CA" 2>&1)
    CMD_EXIT=$?

    echo "$CMD_OUTPUT" | grep -E "INFO|WARN" || true

    if [ $CMD_EXIT -ne 0 ]; then
        echo -e "${RED}[ERROR]${NC} Anchor update failed for $ORG_MSP!"
        echo "────────────────────────────────────────"
        echo "$CMD_OUTPUT"
        echo "────────────────────────────────────────"
        rm -rf "$TMP_DIR"
        log_error "Anchor update failed (exit: $CMD_EXIT)"
    fi

    rm -rf "$TMP_DIR"
    log_success "Anchor peer set for $ORG_MSP ✓"
}
# ─────────────────────────────────────────────────────────────
# PUBLIC: Main channel setup — ek buyer ke liye poora flow
# ─────────────────────────────────────────────────────────────
setup_buyer_channel() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local BUYER_MSP=$3
    local BUYER_PEER_PORT=$4

    local CHANNEL_NAME="ch-rgl-${BUYER_ID}"
    local BUYER_DOMAIN="${BUYER_ID}.internal"
    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    local ARTIFACTS_DIR="$ROOT_DIR/network/channel-artifacts"
    local CONFIG_DIR="$ROOT_DIR/network/config"
    local ORDERER_TLS_DIR="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers"
    local ORDERER_CA="$ORDERER_TLS_DIR/orderer0.rgl-network.internal/tls/ca.crt"

    log_step "CHANNEL: Setting up $CHANNEL_NAME"

    # ── Step 0: configtx.yaml update ──────────────────────────
    _add_buyer_org_to_configtx \
        "$ROOT_DIR" "$BUYER_ID" "$BUYER_MSP" "$BUYER_DOMAIN"

    # ── Step 1: Channel genesis block generate ────────────────
    log_info "Generating channel genesis block..."

    local CMD_OUTPUT CMD_EXIT_CODE

    CMD_OUTPUT=$(configtxgen \
        -profile "ch-rgl-${BUYER_ID}" \
        -outputBlock "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" \
        -channelID "$CHANNEL_NAME" \
        -configPath "$CONFIG_DIR" 2>&1)
    CMD_EXIT_CODE=$?

    if [ $CMD_EXIT_CODE -ne 0 ]; then
        echo "────────────────────────────────────────"
        echo "$CMD_OUTPUT"
        echo "────────────────────────────────────────"
        log_error "configtxgen failed for $CHANNEL_NAME (exit: $CMD_EXIT_CODE)"
    fi
    log_success "Channel genesis block created ✓"

    # ── Step 2: Orderers pe channel join (osnadmin via docker) ──
    log_info "Joining channel on orderers via osnadmin..."

    local ORDERER_NAMES=(orderer0 orderer1 orderer2)

    for i in 0 1 2; do
        local ORD="${ORDERER_NAMES[$i]}"
        local ORD_FQDN="${ORD}.rgl-network.internal"

        log_info "Joining ${ORD_FQDN}:7053..."

        CMD_OUTPUT=$(docker run --rm \
            --network rgl-fabric-network \
            -v "$CRYPTO_DIR:/crypto" \
            -v "$ARTIFACTS_DIR:/artifacts" \
            hyperledger/fabric-tools:2.5.4 \
            osnadmin channel join \
                --channelID "$CHANNEL_NAME" \
                --config-block "/artifacts/${CHANNEL_NAME}.block" \
                -o "${ORD_FQDN}:7053" \
                --ca-file "/crypto/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt" \
                --client-cert "/crypto/ordererOrganizations/rgl-network.internal/orderers/${ORD_FQDN}/tls/server.crt" \
                --client-key  "/crypto/ordererOrganizations/rgl-network.internal/orderers/${ORD_FQDN}/tls/server.key" 2>&1)
        CMD_EXIT_CODE=$?

        if [ $CMD_EXIT_CODE -ne 0 ]; then
            echo "$CMD_OUTPUT"
            log_error "osnadmin join failed for ${ORD_FQDN} (exit: $CMD_EXIT_CODE)"
        fi
        log_success "${ORD_FQDN} joined $CHANNEL_NAME ✓"
    done

    # ── Step 3: RGL Peer join ─────────────────────────────────
    log_info "RGL peer joining channel..."

    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    if peer channel list 2>/dev/null | grep -q "^${CHANNEL_NAME}$"; then
        log_success "RGL peer already joined $CHANNEL_NAME — skipping ✓"
    else
        CMD_OUTPUT=$(peer channel join \
            -b "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" 2>&1)
        CMD_EXIT_CODE=$?

        if [ $CMD_EXIT_CODE -ne 0 ]; then
            echo "────────────────────────────────────────"
            echo "$CMD_OUTPUT"
            echo "────────────────────────────────────────"
            log_error "RGL peer join failed (exit: $CMD_EXIT_CODE)"
        fi
        log_success "RGL peer joined $CHANNEL_NAME ✓"
    fi
    # 30 sec delay
    sleep 30



    # ── Step 4: Buyer Peer join ───────────────────────────────
    log_info "Buyer peer joining channel (port: $BUYER_PEER_PORT)..."

    export CORE_PEER_LOCALMSPID="${BUYER_MSP}"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/Admin@${BUYER_DOMAIN}/msp"
    export CORE_PEER_ADDRESS="peer0.${BUYER_DOMAIN}:7051"
    export CORE_PEER_TLS_ENABLED="true"
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"

    if peer channel list 2>/dev/null | grep -q "^${CHANNEL_NAME}$"; then
        log_success "Buyer peer already joined $CHANNEL_NAME — skipping ✓"
    else
        CMD_OUTPUT=$(peer channel join \
            -b "$ARTIFACTS_DIR/${CHANNEL_NAME}.block" 2>&1)
        CMD_EXIT_CODE=$?
        sleep 10
        if [ $CMD_EXIT_CODE -ne 0 ]; then
            echo "────────────────────────────────────────"
            echo "$CMD_OUTPUT"
            echo "────────────────────────────────────────"
            log_error "Buyer peer join failed (exit: $CMD_EXIT_CODE)"
        fi
        log_success "Buyer peer joined $CHANNEL_NAME ✓"
    fi
     sleep 15
        # ── Step 3b: TLS certs fix karo channel config mein ──────
    _fix_tls_certs_in_channel \
        "$ROOT_DIR" "$CHANNEL_NAME" "$BUYER_MSP" "$BUYER_DOMAIN"

    # ── Step 5: RGL Anchor Peer ───────────────────────────────
    log_info "Setting RGL anchor peer..."
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_TLS_ENABLED="true"

    _set_anchor_peer \
        "$ROOT_DIR" \
        "$CHANNEL_NAME" \
        "RGLMSP" \
        "peer0.rgl.internal" \
        "7051" \
        "peer0.rgl.internal:7051" \
        "$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    log_success "RGL anchor peer set ✓"
    log_success "Channel $CHANNEL_NAME setup complete ✓"
}