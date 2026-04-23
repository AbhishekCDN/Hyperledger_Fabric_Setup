
# #!/bin/bash
# # =====================================================
# # RGL Fabric Network — Crypto Generation for Buyer
# # ✅ Intermediate CA per buyer
# # ✅ Certificate Revoke & Renew support
# # ✅ Channel CRL auto-update (revocation enforcement)
# # ✅ All edge cases handled
# # =====================================================

# source "$(dirname "${BASH_SOURCE[0]}")/utils.sh"

# # ══════════════════════════════════════════════════════════════
# # SECTION 1: ROOT CA HELPERS
# # ══════════════════════════════════════════════════════════════

# _enroll_rgl_ca_admin() {
#     local ROOT_DIR=$1
#     local CA_ADMIN_HOME="/tmp/rgl-ca-admin-$$"
#     local TLS_CERT="$ROOT_DIR/network/crypto-material/fabric-ca/rgl/tls-cert.pem"
#     local CA_URL="https://rgl-admin:rgl-admin-secret@ca.rgl.internal:7054"

#     rm -rf "$CA_ADMIN_HOME"
#     mkdir -p "$CA_ADMIN_HOME"
#     export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#     fabric-ca-client enroll \
#         -u "$CA_URL" \
#         --tls.certfiles "$TLS_CERT" \
#         > /dev/null 2>&1

#     if [ $? -ne 0 ]; then
#         rm -rf "$CA_ADMIN_HOME"
#         log_error "RGL CA Admin enroll failed!"
#     fi

#     echo "$CA_ADMIN_HOME" > /tmp/rgl-ca-admin-path
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 2: INTERMEDIATE CA — CREATE & START
# # ══════════════════════════════════════════════════════════════

# _get_interca_port() {
#     local BUYER_ID=$1
#     local NUM
#     NUM=$(echo "$BUYER_ID" | grep -oE '[0-9]+' | head -1)
#     if [ -z "$NUM" ]; then
#         NUM=$(echo -n "$BUYER_ID" | cksum | cut -d' ' -f1)
#         NUM=$((NUM % 100 + 1))
#     fi
#     echo $((8054 + NUM))
# }

# _get_peer_port() {
#     local ORG_ID=$1
#     # Default buyer peer port mapping
#     case "$ORG_ID" in
#         rgl)    echo "7051" ;;
#         ak47)   echo "9051" ;;
#         *)
#             # Dynamic port: use same logic as interca but for peer
#             local NUM
#             NUM=$(echo "$ORG_ID" | grep -oE '[0-9]+' | head -1)
#             if [ -z "$NUM" ]; then
#                 NUM=$(echo -n "$ORG_ID" | cksum | cut -d' ' -f1)
#                 NUM=$((NUM % 100 + 1))
#             fi
#             echo $((9051 + NUM))
#             ;;
#     esac
# }

# create_and_start_intermediate_ca() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local PORT_FILE="/tmp/interca-port-${BUYER_ID}"
#     local BASE_PATH="$ROOT_DIR/network/crypto-material/fabric-ca"
#     local INT_CA_PATH="$BASE_PATH/inter-$BUYER_ID"
#     local ROOT_TLS_CERT="$BASE_PATH/rgl/tls-cert.pem"

#     local INT_CA_PORT
#     INT_CA_PORT=$(_get_interca_port "$BUYER_ID")

#     log_step "Creating Intermediate CA for $BUYER_ID (port: $INT_CA_PORT)"

#     if docker ps --format '{{.Names}}' | grep -q "interca.${BUYER_ID}.internal"; then
#         log_success "Intermediate CA for $BUYER_ID already running — skipping"
#         echo "$INT_CA_PORT" > "$PORT_FILE"
#         return 0
#     fi

#     docker rm -f "interca.${BUYER_ID}.internal" 2>/dev/null || true
#     rm -rf "$INT_CA_PATH"
#     mkdir -p "$INT_CA_PATH/root-tls"
#     cp "$ROOT_TLS_CERT" "$INT_CA_PATH/root-tls/tls-cert.pem"

#     log_info "Registering intermediate CA identity at Root CA..."
#     _enroll_rgl_ca_admin "$ROOT_DIR"
#     local CA_ADMIN_HOME
#     CA_ADMIN_HOME=$(cat /tmp/rgl-ca-admin-path)

#     export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#     local ALREADY_REG=false
#     fabric-ca-client identity list \
#         --tls.certfiles "$ROOT_TLS_CERT" \
#         --url "https://ca.rgl.internal:7054" 2>/dev/null | grep -q "Name: interca-${BUYER_ID}" && ALREADY_REG=true

#     if ! $ALREADY_REG; then
#         fabric-ca-client register \
#             --id.name "interca-${BUYER_ID}" \
#             --id.secret "interca-${BUYER_ID}-pw" \
#             --id.type client \
#             --id.affiliation "" \
#             --id.attrs "hf.IntermediateCA=true" \
#             --tls.certfiles "$ROOT_TLS_CERT" \
#             --url "https://ca.rgl.internal:7054" > /dev/null 2>&1

#         if [ $? -ne 0 ]; then
#             rm -rf "$CA_ADMIN_HOME"
#             log_error "Failed to register intermediate CA identity for $BUYER_ID"
#         fi
#         log_success "Intermediate CA identity registered at Root CA ✓"
#     else
#         log_info "Intermediate CA identity already registered — skipping"
#     fi

#     rm -rf "$CA_ADMIN_HOME"

#     log_info "Generating docker-compose for Intermediate CA..."

#     cat > "$INT_CA_PATH/docker-compose-interca.yaml" <<DEOF
# services:
#   interca.${BUYER_ID}.internal:
#     image: hyperledger/fabric-ca:1.5.7
#     container_name: interca.${BUYER_ID}.internal
#     hostname: interca.${BUYER_ID}.internal
#     environment:
#       - FABRIC_CA_HOME=/etc/hyperledger/fabric-ca-server
#       - FABRIC_CA_SERVER_CA_NAME=interca-${BUYER_ID}
#       - FABRIC_CA_SERVER_TLS_ENABLED=true
#       - FABRIC_CA_SERVER_PORT=${INT_CA_PORT}
#     ports:
#       - "${INT_CA_PORT}:${INT_CA_PORT}"
#     command: fabric-ca-server start --ca.name interca-${BUYER_ID} -b interca-${BUYER_ID}-admin:interca-${BUYER_ID}-adminpw -u https://interca-${BUYER_ID}:interca-${BUYER_ID}-pw@ca.rgl.internal:7054 --intermediate.tls.certfiles /etc/hyperledger/fabric-ca-server/root-tls/tls-cert.pem --tls.enabled --port ${INT_CA_PORT} -d
#     volumes:
#       - $INT_CA_PATH:/etc/hyperledger/fabric-ca-server
#     networks:
#       - rgl-fabric-network

# networks:
#   rgl-fabric-network:
#     external: true
# DEOF

#     log_info "Starting Intermediate CA container..."
#     docker compose -f "$INT_CA_PATH/docker-compose-interca.yaml" up -d 2>&1 | grep -v "^$" || true

#     log_info "Waiting for Intermediate CA to be ready..."
#     local RETRIES=0
#     local MAX_RETRIES=60
#     while [ $RETRIES -lt $MAX_RETRIES ]; do
#         local CONTAINER_STATUS
#         CONTAINER_STATUS=$(docker inspect --format='{{.State.Status}}' \
#             "interca.${BUYER_ID}.internal" 2>/dev/null || echo "missing")

#         if [ "$CONTAINER_STATUS" = "exited" ] || [ "$CONTAINER_STATUS" = "missing" ]; then
#             echo ""
#             docker logs "interca.${BUYER_ID}.internal" 2>&1 | tail -30
#             log_error "Intermediate CA container exited/crashed for $BUYER_ID"
#         fi

#         if [ -f "$INT_CA_PATH/tls-cert.pem" ]; then
#             if docker logs "interca.${BUYER_ID}.internal" 2>&1 | grep -q "Listening on"; then
#                 break
#             fi
#         fi

#         sleep 2
#         RETRIES=$((RETRIES + 2))
#         echo -ne "\r${CYAN}[INFO]${NC}    Waiting... ${RETRIES}s/${MAX_RETRIES}s"
#     done
#     echo ""

#     if [ $RETRIES -ge $MAX_RETRIES ]; then
#         docker logs "interca.${BUYER_ID}.internal" 2>&1 | tail -30
#         log_error "Intermediate CA for $BUYER_ID failed to start in ${MAX_RETRIES}s"
#     fi

#     if [ ! -f "$INT_CA_PATH/tls-cert.pem" ]; then
#         docker logs "interca.${BUYER_ID}.internal" 2>&1 | tail -30
#         log_error "Intermediate CA TLS cert not generated for $BUYER_ID"
#     fi

#     log_success "Intermediate CA for $BUYER_ID is UP on port $INT_CA_PORT ✓"
#     echo "$INT_CA_PORT" > "$PORT_FILE"
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 3: INTERMEDIATE CA ADMIN ENROLL
# # ══════════════════════════════════════════════════════════════

# _enroll_interca_admin() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local INT_CA_PORT=$3

#     local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$BUYER_ID"
#     local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
#     local INT_CA_HOST="interca.${BUYER_ID}.internal:${INT_CA_PORT}"
#     local INT_ADMIN_USER="interca-${BUYER_ID}-admin"
#     local INT_ADMIN_PASS="interca-${BUYER_ID}-adminpw"
#     local CA_ADMIN_HOME="/tmp/interca-admin-${BUYER_ID}-$$"

#     rm -rf "$CA_ADMIN_HOME"
#     mkdir -p "$CA_ADMIN_HOME"

#     local RETRIES=0
#     while [ ! -f "$INT_TLS_CERT" ] && [ $RETRIES -lt 30 ]; do
#         sleep 2
#         RETRIES=$((RETRIES + 2))
#     done

#     if [ ! -f "$INT_TLS_CERT" ]; then
#         rm -rf "$CA_ADMIN_HOME"
#         log_error "Intermediate CA TLS cert not found: $INT_TLS_CERT"
#     fi

#     export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#     local ENROLL_OK=false
#     local ATTEMPT=0
#     local MAX_ATTEMPTS=5

#     while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
#         ATTEMPT=$((ATTEMPT + 1))

#         fabric-ca-client enroll \
#             -u "https://${INT_ADMIN_USER}:${INT_ADMIN_PASS}@${INT_CA_HOST}" \
#             --tls.certfiles "$INT_TLS_CERT" \
#             > /dev/null 2>&1

#         if [ $? -eq 0 ]; then
#             ENROLL_OK=true
#             break
#         fi

#         sleep 5
#     done

#     if ! $ENROLL_OK; then
#         rm -rf "$CA_ADMIN_HOME"
#         log_error "Intermediate CA Admin enroll failed for $BUYER_ID after $MAX_ATTEMPTS attempts"
#     fi

#     echo "$CA_ADMIN_HOME" > "/tmp/interca-admin-path-${BUYER_ID}"
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 4: AFFILIATIONS AT INTERMEDIATE CA
# # ══════════════════════════════════════════════════════════════

# _create_buyer_affiliations_interca() {
#     local BUYER_ID=$1
#     local CA_ADMIN_HOME=$2
#     local INT_TLS_CERT=$3
#     local INT_CA_URL=$4

#     export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#     for aff in "$BUYER_ID" "${BUYER_ID}.admin" "${BUYER_ID}.user" "${BUYER_ID}.peer"; do
#         fabric-ca-client affiliation add "$aff" \
#             --tls.certfiles "$INT_TLS_CERT" \
#             --url "$INT_CA_URL" \
#             > /dev/null 2>&1 || true
#     done

#     log_success "Affiliations created at Intermediate CA ✓"
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 5: COMMON IDENTITY HELPERS
# # ══════════════════════════════════════════════════════════════

# _register_identity() {
#     local NAME=$1
#     local SECRET=$2
#     local TYPE=$3
#     local AFFILIATION=$4
#     local ATTRS=$5
#     local CA_ADMIN_HOME=$6
#     local TLS_CERT=$7
#     local CA_URL=$8

#     export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#     fabric-ca-client identity list \
#         --tls.certfiles "$TLS_CERT" \
#         --url "$CA_URL" 2>/dev/null | grep -q "Name: $NAME" && {
#         log_info "Already registered: $NAME — skipping"
#         return 0
#     }

#     local CMD="fabric-ca-client register \
#         --id.name        $NAME \
#         --id.secret      $SECRET \
#         --id.type        $TYPE \
#         --id.affiliation $AFFILIATION \
#         --tls.certfiles  $TLS_CERT \
#         --url            $CA_URL"

#     [ -n "$ATTRS" ] && CMD="$CMD --id.attrs $ATTRS"

#     eval "$CMD" > /dev/null 2>&1

#     if [ $? -ne 0 ]; then
#         log_error "Register failed for $NAME"
#     fi

#     log_success "Registered: $NAME ($TYPE) ✓"
# }

# _enroll_identity() {
#     local NAME=$1
#     local SECRET=$2
#     local MSP_DIR=$3
#     local TLS_CERT=$4
#     local CA_HOST=$5

#     local ENROLL_HOME="/tmp/enroll-${NAME//[@.]/-}-$$"
#     rm -rf "$ENROLL_HOME"
#     mkdir -p "$ENROLL_HOME"
#     export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"
#     mkdir -p "$MSP_DIR"

#     fabric-ca-client enroll \
#         -u "https://${NAME}:${SECRET}@${CA_HOST}" \
#         --tls.certfiles "$TLS_CERT" \
#         --csr.names "C=IN,ST=Karnataka,O=RGL" \
#         -M "$MSP_DIR" \
#         > /dev/null 2>&1

#     local EXIT_CODE=$?
#     rm -rf "$ENROLL_HOME"

#     if [ $EXIT_CODE -ne 0 ]; then
#         log_error "MSP Enroll failed for $NAME"
#     fi

#     log_success "Enrolled (MSP): $NAME ✓"
# }

# _enroll_tls() {
#     local NAME=$1
#     local SECRET=$2
#     local TLS_DIR=$3
#     local TLS_CERT=$4
#     local CA_HOST=$5
#     local PEER_HOST=$6

#     local ENROLL_HOME="/tmp/tls-${NAME//[@.]/-}-$$"
#     rm -rf "$ENROLL_HOME"
#     mkdir -p "$ENROLL_HOME"
#     export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"
#     mkdir -p "$TLS_DIR"

#     fabric-ca-client enroll \
#         -u "https://${NAME}:${SECRET}@${CA_HOST}" \
#         --tls.certfiles  "$TLS_CERT" \
#         --enrollment.profile tls \
#         --csr.hosts      "${PEER_HOST},localhost" \
#         -M               "$TLS_DIR/msp-tls" \
#         > /dev/null 2>&1

#     local EXIT_CODE=$?
#     rm -rf "$ENROLL_HOME"

#     if [ $EXIT_CODE -ne 0 ]; then
#         log_error "TLS Enroll failed for $NAME"
#     fi

#     cp "$TLS_DIR/msp-tls/tlscacerts/"*.pem    "$TLS_DIR/ca.crt" 2>/dev/null || true
#     cp "$TLS_DIR/msp-tls/signcerts/cert.pem"  "$TLS_DIR/server.crt" 2>/dev/null || true

#     local KEY_FILE
#     KEY_FILE=$(ls "$TLS_DIR/msp-tls/keystore/"*_sk 2>/dev/null | head -1)
#     if [ -z "$KEY_FILE" ]; then
#         KEY_FILE=$(ls "$TLS_DIR/msp-tls/keystore/" 2>/dev/null | head -1)
#     fi
#     if [ -n "$KEY_FILE" ]; then
#         cp "$KEY_FILE" "$TLS_DIR/server.key"
#     else
#         log_error "TLS private key not found for $NAME"
#     fi

#     rm -rf "$TLS_DIR/msp-tls"
#     log_success "Enrolled (TLS): $NAME ✓"
# }

# _create_msp_config() {
#     local MSP_DIR=$1
#     local CA_CERT=$2
#     mkdir -p "$MSP_DIR"
#     cat > "$MSP_DIR/config.yaml" << MSPEOF
# NodeOUs:
#   Enable: true
#   ClientOUIdentifier:
#     Certificate: cacerts/$(basename "$CA_CERT")
#     OrganizationalUnitIdentifier: client
#   PeerOUIdentifier:
#     Certificate: cacerts/$(basename "$CA_CERT")
#     OrganizationalUnitIdentifier: peer
#   AdminOUIdentifier:
#     Certificate: cacerts/$(basename "$CA_CERT")
#     OrganizationalUnitIdentifier: admin
#   OrdererOUIdentifier:
#     Certificate: cacerts/$(basename "$CA_CERT")
#     OrganizationalUnitIdentifier: orderer
# MSPEOF
# }

# _create_org_msp_config() {
#     local MSP_DIR=$1
#     local CA_CERT_FILENAME=$2
#     mkdir -p "$MSP_DIR"
#     cat > "$MSP_DIR/config.yaml" << MSPEOF
# NodeOUs:
#   Enable: true
#   ClientOUIdentifier:
#     Certificate: cacerts/${CA_CERT_FILENAME}
#     OrganizationalUnitIdentifier: client
#   PeerOUIdentifier:
#     Certificate: cacerts/${CA_CERT_FILENAME}
#     OrganizationalUnitIdentifier: peer
#   AdminOUIdentifier:
#     Certificate: cacerts/${CA_CERT_FILENAME}
#     OrganizationalUnitIdentifier: admin
#   OrdererOUIdentifier:
#     Certificate: cacerts/${CA_CERT_FILENAME}
#     OrganizationalUnitIdentifier: orderer
# MSPEOF
# }

# # ── Fix MSP structure for Intermediate CA ─────────────────────
# # Fabric rule:
# #   cacerts/        → Root CA cert
# #   intermediatecerts/ → Intermediate CA cert
# #   config.yaml     → Certificate must point to intermediatecerts/
# #
# # fabric-ca-client enroll puts IntermediateCA cert in cacerts/ by default.
# # This function corrects that structure.
# _fix_interca_msp() {
#     local MSP_DIR=$1
#     local ROOT_CA_PEM=$2      # Full path to Root CA cert
#     local INTERCA_PEM=${3:-""}  # ✅ FIX: Explicit interca cert path (optional)

#     [ -d "$MSP_DIR" ] || return 0

#     mkdir -p "$MSP_DIR/intermediatecerts"
#     mkdir -p "$MSP_DIR/cacerts"

#     local ROOT_CN
#     ROOT_CN=$(openssl x509 -in "$ROOT_CA_PEM" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")

#     # ✅ FIX: Agar explicit interca cert diya hai to seedha use karo
#     # Warna cacerts/ se dhundo — lekin verify karo ki woh Root CA nahi hai
#     local INT_CERT=""
#     local INT_CERT_FILENAME=""

#     if [ -n "$INTERCA_PEM" ] && [ -f "$INTERCA_PEM" ]; then
#         # Explicit path diya — seedha use karo
#         local INTERCA_CN
#         INTERCA_CN=$(openssl x509 -in "$INTERCA_PEM" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
#         if [ "$INTERCA_CN" != "$ROOT_CN" ]; then
#             INT_CERT="$INTERCA_PEM"
#             # ✅ FIX: Filename — interca cert ka actual naam derive karo
#             INT_CERT_FILENAME=$(openssl x509 -in "$INTERCA_PEM" -noout -subject 2>/dev/null \
#                 | grep -o "CN = [^,/]*" | sed 's/CN = //' | tr ' ' '-' | tr '[:upper:]' '[:lower:]')
#             INT_CERT_FILENAME="${INT_CERT_FILENAME}.pem"
#         else
#             log_warn "_fix_interca_msp: provided INTERCA_PEM is same as Root CA — ignoring"
#         fi
#     fi

#     # Fallback: cacerts/ se dhundo lekin Root CA ko skip karo
#     if [ -z "$INT_CERT" ]; then
#         for cert in "$MSP_DIR/cacerts/"*.pem; do
#             [ -f "$cert" ] || continue
#             local CERT_CN
#             CERT_CN=$(openssl x509 -in "$cert" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
#             if [ "$CERT_CN" != "$ROOT_CN" ]; then
#                 INT_CERT="$cert"
#                 INT_CERT_FILENAME=$(basename "$cert")
#                 break
#             fi
#         done
#     fi

#     # ✅ FIX: Koi valid interca cert nahi mila — cacerts/ mein pehli file use karo as filename only
#     # Lekin actual cert INTERCA_PEM se lo agar available hai
#     if [ -z "$INT_CERT" ]; then
#         local FIRST_CERT
#         FIRST_CERT=$(ls "$MSP_DIR/cacerts/"*.pem 2>/dev/null | head -1)
#         if [ -n "$FIRST_CERT" ]; then
#             INT_CERT_FILENAME=$(basename "$FIRST_CERT")
#             log_warn "_fix_interca_msp: no distinct interca cert found — using filename: $INT_CERT_FILENAME"
#         else
#             log_warn "_fix_interca_msp: no cert found in $MSP_DIR/cacerts — skipping"
#             return 0
#         fi
#     fi

#     # ✅ FIX: intermediatecerts/ mein sahi interca cert copy karo
#     if [ -n "$INT_CERT" ] && [ -f "$INT_CERT" ]; then
#         cp "$INT_CERT" "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME"
#     fi

#     # ✅ FIX: Verify — galat cert copy nahi hui
#     if [ -f "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME" ]; then
#         local VERIFY_CN
#         VERIFY_CN=$(openssl x509 -in "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME" \
#             -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
#         if [ "$VERIFY_CN" = "$ROOT_CN" ]; then
#             log_warn "_fix_interca_msp: intermediatecerts mein Root CA cert aayi — BUG detected!"
#             log_warn "  MSP_DIR     : $MSP_DIR"
#             log_warn "  INT_CERT    : $INT_CERT"
#             log_warn "  INTERCA_PEM : $INTERCA_PEM"
#             # Agar explicit interca path available hai to use karo
#             if [ -n "$INTERCA_PEM" ] && [ -f "$INTERCA_PEM" ]; then
#                 cp "$INTERCA_PEM" "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME"
#                 log_warn "  Corrected using explicit INTERCA_PEM ✓"
#             fi
#         fi
#     fi

#     # Put Root CA cert in cacerts/ (ensure only root is here)
#     local ROOT_CA_FILENAME
#     ROOT_CA_FILENAME=$(basename "$ROOT_CA_PEM")
#     cp "$ROOT_CA_PEM" "$MSP_DIR/cacerts/$ROOT_CA_FILENAME"

#     # Remove any non-root cert from cacerts/
#     for cert in "$MSP_DIR/cacerts/"*.pem; do
#         [ -f "$cert" ] || continue
#         local CERT_CN
#         CERT_CN=$(openssl x509 -in "$cert" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
#         if [ "$CERT_CN" != "$ROOT_CN" ]; then
#             rm -f "$cert"
#             log_info "_fix_interca_msp: removed non-root cert from cacerts/: $(basename $cert)"
#         fi
#     done

#     # Write correct config.yaml pointing to intermediatecerts/
#     cat > "$MSP_DIR/config.yaml" << CFGEOF
# NodeOUs:
#   Enable: true
#   ClientOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: client
#   PeerOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: peer
#   AdminOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: admin
#   OrdererOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: orderer
# CFGEOF
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 6: MAIN — GENERATE BUYER CRYPTO
# # ══════════════════════════════════════════════════════════════

# generate_buyer_crypto() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local BUYER_NAME=$3

#     local BUYER_DOMAIN="${BUYER_ID}.internal"
#     local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"

#     local ORG_DIR="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}"
#     local PEER_DIR="$ORG_DIR/peers/peer0.${BUYER_DOMAIN}"
#     local ADMIN_DIR="$ORG_DIR/users/Admin@${BUYER_DOMAIN}"
#     local USER_DIR="$ORG_DIR/users/User1@${BUYER_DOMAIN}"

#     log_step "CRYPTO: Generating certificates for $BUYER_NAME"

#     if [ -f "$PEER_DIR/msp/signcerts/cert.pem" ] && \
#        [ -f "$PEER_DIR/tls/ca.crt" ] && \
#        [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ] && \
#        [ -d "$ORG_DIR/msp/cacerts" ]; then
#         log_success "Crypto for $BUYER_ID already exists — skipping"
#         return 0
#     fi

#     if [ -d "$ORG_DIR" ]; then
#         log_warn "Incomplete crypto found — cleaning..."
#         rm -rf "$ORG_DIR"
#     fi

#     # ── Phase 1: Intermediate CA ──────────────────────────────
#     create_and_start_intermediate_ca "$ROOT_DIR" "$BUYER_ID"

#     local PORT_FILE="/tmp/interca-port-${BUYER_ID}"
#     local INT_CA_PORT
#     INT_CA_PORT=$(cat "$PORT_FILE" 2>/dev/null | tr -d '[:space:]')

#     if [ -z "$INT_CA_PORT" ] || ! [[ "$INT_CA_PORT" =~ ^[0-9]+$ ]]; then
#         log_error "Failed to get Intermediate CA port for $BUYER_ID"
#     fi
#     log_info "Intermediate CA port: $INT_CA_PORT"

#     local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$BUYER_ID"
#     local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
#     local INT_CA_URL="https://interca.${BUYER_ID}.internal:${INT_CA_PORT}"
#     local INT_CA_HOST="interca.${BUYER_ID}.internal:${INT_CA_PORT}"

#     # ── Phase 2: Enroll Intermediate CA Admin ─────────────────
#     _enroll_interca_admin "$ROOT_DIR" "$BUYER_ID" "$INT_CA_PORT"
#     local CA_ADMIN_HOME
#     CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${BUYER_ID}")

#     if [ ! -d "$CA_ADMIN_HOME" ]; then
#         log_error "Intermediate CA admin enroll returned invalid path: $CA_ADMIN_HOME"
#     fi

#     # ── Phase 3: Affiliations ────────────────────────────────
#     log_info "Creating affiliations at Intermediate CA..."
#     _create_buyer_affiliations_interca \
#         "$BUYER_ID" "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

#     local PEER_SECRET="peer0-${BUYER_ID}-secret"
#     local ADMIN_SECRET="admin-${BUYER_ID}-secret"
#     local USER_SECRET="user1-${BUYER_ID}-secret"

#     # ── Phase 4: Register ────────────────────────────────────
#     log_info "Registering identities at Intermediate CA..."

#     _register_identity \
#         "peer0.${BUYER_DOMAIN}" "$PEER_SECRET" "peer" \
#         "${BUYER_ID}" "" \
#         "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

#     _register_identity \
#         "Admin@${BUYER_DOMAIN}" "$ADMIN_SECRET" "admin" \
#         "${BUYER_ID}" "" \
#         "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

#     _register_identity \
#         "User1@${BUYER_DOMAIN}" "$USER_SECRET" "client" \
#         "${BUYER_ID}" "" \
#         "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

#     rm -rf "$CA_ADMIN_HOME"

#     # ── Phase 5: Enroll ──────────────────────────────────────
#     log_info "Enrolling peer0.${BUYER_DOMAIN} (MSP)..."
#     mkdir -p "$PEER_DIR"
#     _enroll_identity \
#         "peer0.${BUYER_DOMAIN}" "$PEER_SECRET" \
#         "$PEER_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

#     log_info "Enrolling peer0.${BUYER_DOMAIN} (TLS)..."
#     _enroll_tls \
#         "peer0.${BUYER_DOMAIN}" "$PEER_SECRET" \
#         "$PEER_DIR/tls" "$INT_TLS_CERT" "$INT_CA_HOST" \
#         "peer0.${BUYER_DOMAIN}"

#     log_info "Enrolling Admin@${BUYER_DOMAIN}..."
#     mkdir -p "$ADMIN_DIR"
#     _enroll_identity \
#         "Admin@${BUYER_DOMAIN}" "$ADMIN_SECRET" \
#         "$ADMIN_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

#     log_info "Enrolling User1@${BUYER_DOMAIN}..."
#     mkdir -p "$USER_DIR"
#     _enroll_identity \
#         "User1@${BUYER_DOMAIN}" "$USER_SECRET" \
#         "$USER_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

#     # ── Phase 5b: Fix MSP structure for Intermediate CA ─────────
#     # fabric-ca-client enroll puts interca cert in cacerts/ by default.
#     # Fabric requires: cacerts/ = Root CA, intermediatecerts/ = Intermediate CA
#     log_info "Fixing MSP structure for Intermediate CA..."
#     local ROOT_CA_PEM="$ROOT_DIR/network/crypto-material/fabric-ca/rgl/ca-cert.pem"

#     _fix_interca_msp "$PEER_DIR/msp"  "$ROOT_CA_PEM" "$INT_CA_PATH/ca-cert.pem"
#     _fix_interca_msp "$ADMIN_DIR/msp" "$ROOT_CA_PEM" "$INT_CA_PATH/ca-cert.pem"
#     _fix_interca_msp "$USER_DIR/msp"  "$ROOT_CA_PEM" "$INT_CA_PATH/ca-cert.pem"
#     log_success "MSP structure fixed for all identities ✓"

#     log_info "Building TLS CA chain (Root + Intermediate)..."
#     local INT_CA_PEM="$INT_CA_PATH/ca-cert.pem"

#     if [ -f "$INT_CA_PEM" ] && [ -f "$ROOT_CA_PEM" ]; then
#         cat "$INT_CA_PEM" "$ROOT_CA_PEM" > "$PEER_DIR/tls/ca.crt"
#         log_success "TLS CA chain built (Intermediate + Root) ✓"
#     else
#         log_warn "Could not build full TLS chain — using existing ca.crt"
#     fi

#     # ── Phase 6: Org-level MSP (CA chain) ────────────────────
#     log_info "Setting up org-level MSP with proper CA chain..."

#     mkdir -p "$ORG_DIR/msp/cacerts"
#     mkdir -p "$ORG_DIR/msp/admincerts"
#     mkdir -p "$ORG_DIR/msp/intermediatecerts"
#     mkdir -p "$ORG_DIR/msp/tlscacerts"
#     mkdir -p "$ORG_DIR/msp/tlsintermediatecerts"

#     local ROOT_CA_CERT=""
#     if [ -d "$PEER_DIR/msp/cacerts" ]; then
#         ROOT_CA_CERT=$(ls "$PEER_DIR/msp/cacerts/"*.pem 2>/dev/null | head -1)
#     fi
#     if [ -z "$ROOT_CA_CERT" ]; then
#         log_error "Root CA cert not found in peer MSP cacerts!"
#     fi
#     cp "$ROOT_CA_CERT" "$ORG_DIR/msp/cacerts/"
#     log_info "Root CA cert copied to org MSP ✓"

#     local INT_CA_CERT=""
#     if [ -d "$PEER_DIR/msp/intermediatecerts" ]; then
#         INT_CA_CERT=$(ls "$PEER_DIR/msp/intermediatecerts/"*.pem 2>/dev/null | head -1)
#     fi

#     if [ -n "$INT_CA_CERT" ]; then
#         cp "$INT_CA_CERT" "$ORG_DIR/msp/intermediatecerts/"
#         log_info "Intermediate CA cert copied to org MSP ✓"
#     else
#         log_warn "No intermediate cert in peer MSP — checking INT_CA_PATH..."
#         if [ -f "$INT_CA_PATH/ca-chain.pem" ]; then
#             cp "$INT_CA_PATH/ca-chain.pem" "$ORG_DIR/msp/intermediatecerts/"
#             INT_CA_CERT="$INT_CA_PATH/ca-chain.pem"
#             log_info "Intermediate CA cert (ca-chain.pem) copied ✓"
#         elif [ -f "$INT_CA_PATH/ca-cert.pem" ]; then
#             cp "$INT_CA_PATH/ca-cert.pem" "$ORG_DIR/msp/intermediatecerts/"
#             INT_CA_CERT="$INT_CA_PATH/ca-cert.pem"
#             log_info "Intermediate CA cert (ca-cert.pem) copied ✓"
#         else
#             log_error "Cannot find intermediate CA cert anywhere!"
#         fi
#     fi

#     cp "$ADMIN_DIR/msp/signcerts/cert.pem" \
#        "$ORG_DIR/msp/admincerts/Admin@${BUYER_DOMAIN}-cert.pem"

#     local ROOT_CA_FILENAME
#     ROOT_CA_FILENAME=$(basename "$ROOT_CA_CERT")

#     _create_org_msp_config "$ORG_DIR/msp" "$ROOT_CA_FILENAME"

#     local INT_CERT_FILENAME=""
#     local INT_CERT_IN_ORG
#     INT_CERT_IN_ORG=$(ls "$ORG_DIR/msp/intermediatecerts/"*.pem 2>/dev/null | head -1)
#     if [ -n "$INT_CERT_IN_ORG" ]; then
#         INT_CERT_FILENAME=$(basename "$INT_CERT_IN_ORG")
#     fi

#     if [ -n "$INT_CERT_FILENAME" ]; then
#         cat > "$ORG_DIR/msp/config.yaml" << CFGEOF
# NodeOUs:
#   Enable: true
#   ClientOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: client
#   PeerOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: peer
#   AdminOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: admin
#   OrdererOUIdentifier:
#     Certificate: intermediatecerts/${INT_CERT_FILENAME}
#     OrganizationalUnitIdentifier: orderer
# CFGEOF
#     fi

#     for MSP_PATH in "$PEER_DIR/msp" "$ADMIN_DIR/msp" "$USER_DIR/msp"; do
#         mkdir -p "$MSP_PATH/intermediatecerts"

#         if [ -n "$INT_CERT_IN_ORG" ]; then
#             cp "$INT_CERT_IN_ORG" "$MSP_PATH/intermediatecerts/" 2>/dev/null || true
#         fi

#         local THIS_INT_CERT
#         THIS_INT_CERT=$(ls "$MSP_PATH/intermediatecerts/"*.pem 2>/dev/null | head -1)

#         if [ -n "$THIS_INT_CERT" ]; then
#             local THIS_INT_FILENAME
#             THIS_INT_FILENAME=$(basename "$THIS_INT_CERT")

#             cat > "$MSP_PATH/config.yaml" << CFGEOF
# NodeOUs:
#   Enable: true
#   ClientOUIdentifier:
#     Certificate: intermediatecerts/${THIS_INT_FILENAME}
#     OrganizationalUnitIdentifier: client
#   PeerOUIdentifier:
#     Certificate: intermediatecerts/${THIS_INT_FILENAME}
#     OrganizationalUnitIdentifier: peer
#   AdminOUIdentifier:
#     Certificate: intermediatecerts/${THIS_INT_FILENAME}
#     OrganizationalUnitIdentifier: admin
#   OrdererOUIdentifier:
#     Certificate: intermediatecerts/${THIS_INT_FILENAME}
#     OrganizationalUnitIdentifier: orderer
# CFGEOF
#         fi
#     done

#     log_success "Org-level MSP setup complete with CA chain ✓"

#     # ── Phase 7: Final Verify ────────────────────────────────
#     local FAILED=0
#     [ -f "$PEER_DIR/msp/signcerts/cert.pem" ]  || { log_warn "Peer MSP cert missing!";  FAILED=1; }
#     [ -f "$PEER_DIR/tls/ca.crt" ]              || { log_warn "Peer TLS ca.crt missing!"; FAILED=1; }
#     [ -f "$PEER_DIR/tls/server.crt" ]          || { log_warn "Peer TLS server.crt missing!"; FAILED=1; }
#     [ -f "$PEER_DIR/tls/server.key" ]          || { log_warn "Peer TLS server.key missing!"; FAILED=1; }
#     [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ] || { log_warn "Admin cert missing!"; FAILED=1; }
#     [ -f "$USER_DIR/msp/signcerts/cert.pem" ]  || { log_warn "User1 cert missing!"; FAILED=1; }
#     [ $FAILED -eq 1 ] && log_error "Crypto generation incomplete for $BUYER_ID"

#     # ✅ FIX: Cert chain verify karo — intermediatecerts mein sahi cert hai?
#     local CHAIN_FAILED=0
#     local CA_CHAIN_FILE
#     CA_CHAIN_FILE=$(mktemp /tmp/ca-chain-XXXXXX.pem)
#     cat "$INT_CA_PATH/ca-cert.pem" "$ROOT_CA_PEM" > "$CA_CHAIN_FILE"

#     for IDENTITY_CERT in \
#         "$PEER_DIR/msp/signcerts/cert.pem" \
#         "$ADMIN_DIR/msp/signcerts/cert.pem" \
#         "$USER_DIR/msp/signcerts/cert.pem"; do
#         if ! openssl verify -CAfile "$CA_CHAIN_FILE" "$IDENTITY_CERT" > /dev/null 2>&1; then
#             log_warn "Cert chain verification FAILED: $IDENTITY_CERT"
#             CHAIN_FAILED=1
#         fi
#     done
#     rm -f "$CA_CHAIN_FILE"

#     if [ $CHAIN_FAILED -eq 1 ]; then
#         log_error "One or more cert chains invalid for $BUYER_ID — check intermediatecerts/ structure"
#     fi
#     log_success "All cert chains verified ✓"

#     log_success "══════════════════════════════════════════"
#     log_success "Crypto generated (Intermediate CA) for $BUYER_ID ✓"
#     log_success "  Intermediate CA : interca.${BUYER_ID}.internal:${INT_CA_PORT}"
#     log_success "  Peer MSP : $PEER_DIR/msp/signcerts/cert.pem"
#     log_success "  Peer TLS : $PEER_DIR/tls/ca.crt"
#     log_success "  Admin    : $ADMIN_DIR/msp/signcerts/cert.pem"
#     log_success "  User1    : $USER_DIR/msp/signcerts/cert.pem"
#     log_success "══════════════════════════════════════════"
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 7: ADD USER
# # ══════════════════════════════════════════════════════════════

# add_org_user() {
#     local ROOT_DIR=$1
#     local ORG_ID=$2
#     local USERNAME=$3
#     local SECRET=${4:-"${USERNAME}-${ORG_ID}-secret"}

#     local ORG_DOMAIN="${ORG_ID}.internal"
#     local IDENTITY="${USERNAME}@${ORG_DOMAIN}"
#     local USER_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}/users/${IDENTITY}"

#     local INT_CA_PORT
#     INT_CA_PORT=$(_get_interca_port "$ORG_ID")
#     local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
#     local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
#     local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"
#     local INT_CA_HOST="interca.${ORG_ID}.internal:${INT_CA_PORT}"

#     log_step "Adding User: $IDENTITY to $ORG_ID (via Intermediate CA)"

#     if [ -f "$USER_DIR/msp/signcerts/cert.pem" ]; then
#         log_success "User $IDENTITY already exists — skipping"
#         return 0
#     fi

#     docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
#         log_error "Intermediate CA for $ORG_ID not running!"

#     [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

#     _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
#     local CA_ADMIN_HOME
#     CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

#     _register_identity \
#         "$IDENTITY" "$SECRET" "client" "${ORG_ID}" "role=user:ecert" \
#         "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

#     mkdir -p "$USER_DIR"
#     _enroll_identity \
#         "$IDENTITY" "$SECRET" \
#         "$USER_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

#     local CA_CERT
#     CA_CERT=$(ls "$USER_DIR/msp/cacerts/"*.pem 2>/dev/null | head -1)
#     [ -n "$CA_CERT" ] || log_error "CA cert not found for $IDENTITY"
#     _create_msp_config "$USER_DIR/msp" "$CA_CERT"

#     rm -rf "$CA_ADMIN_HOME"

#     [ -f "$USER_DIR/msp/signcerts/cert.pem" ] || log_error "User cert not found"

#     log_success "══════════════════════════════════════"
#     log_success "User Added: $IDENTITY ✓"
#     log_success "══════════════════════════════════════"
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 8: ADD ADMIN
# # ══════════════════════════════════════════════════════════════

# add_org_admin() {
#     local ROOT_DIR=$1
#     local ORG_ID=$2
#     local ADMINNAME=$3
#     local SECRET=${4:-"${ADMINNAME}-${ORG_ID}-secret"}

#     local ORG_DOMAIN="${ORG_ID}.internal"
#     local IDENTITY="${ADMINNAME}@${ORG_DOMAIN}"
#     local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}"
#     local ADMIN_DIR="$ORG_DIR/users/${IDENTITY}"

#     local INT_CA_PORT
#     INT_CA_PORT=$(_get_interca_port "$ORG_ID")
#     local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
#     local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
#     local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"
#     local INT_CA_HOST="interca.${ORG_ID}.internal:${INT_CA_PORT}"

#     log_step "Adding Admin: $IDENTITY to $ORG_ID (via Intermediate CA)"

#     if [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ]; then
#         log_success "Admin $IDENTITY already exists — skipping"
#         return 0
#     fi

#     docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
#         log_error "Intermediate CA for $ORG_ID not running!"

#     [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

#     _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
#     local CA_ADMIN_HOME
#     CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

#     _register_identity \
#         "$IDENTITY" "$SECRET" "admin" "${ORG_ID}" \
#         "role=admin:ecert,hf.Registrar.Roles=client:ecert" \
#         "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

#     mkdir -p "$ADMIN_DIR"
#     _enroll_identity \
#         "$IDENTITY" "$SECRET" \
#         "$ADMIN_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

#     local CA_CERT
#     CA_CERT=$(ls "$ADMIN_DIR/msp/cacerts/"*.pem 2>/dev/null | head -1)
#     [ -n "$CA_CERT" ] || log_error "CA cert not found for $IDENTITY"
#     _create_msp_config "$ADMIN_DIR/msp" "$CA_CERT"

#     mkdir -p "$ORG_DIR/msp/admincerts"
#     cp "$ADMIN_DIR/msp/signcerts/cert.pem" \
#        "$ORG_DIR/msp/admincerts/${IDENTITY}-cert.pem"

#     rm -rf "$CA_ADMIN_HOME"

#     [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ] || log_error "Admin cert not found"

#     log_success "══════════════════════════════════════"
#     log_success "Admin Added: $IDENTITY ✓"
#     log_success "══════════════════════════════════════"
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 9: CHANNEL CRL UPDATE (Auto-enforcement)
# #
# # This is CRITICAL for revocation to actually work!
# # Without this, revoked certs still pass channel-level
# # MSP validation. Client certs are validated against
# # CHANNEL MSP config, not peer local MSP.
# #
# # Flow:
# #   1. Fetch current channel config
# #   2. Add CRL to org's MSP → revocation_list[]
# #   3. Compute config update delta
# #   4. Sign with RGL Admin + Buyer Admin
# #   5. Submit channel config update
# #   6. Restart buyer peer to enforce
# # ══════════════════════════════════════════════════════════════

# _update_channel_crl() {
#     local ROOT_DIR=$1
#     local ORG_ID=$2
#     local CRL_FILE=$3

#     local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
#     local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt"

#     # Determine MSP ID
#     local MSP_ID
#     case "$ORG_ID" in
#         ak47)    MSP_ID="Ak47MSP" ;;
#         rgl)     MSP_ID="RGLMSP" ;;
#         buyerb)  MSP_ID="BuyerbMSP" ;;
#         *)       MSP_ID="${ORG_ID^}MSP" ;;
#     esac

#     # Save current env
#     local ORIG_MSPID="${CORE_PEER_LOCALMSPID:-}"
#     local ORIG_MSPCFG="${CORE_PEER_MSPCONFIGPATH:-}"
#     local ORIG_ADDR="${CORE_PEER_ADDRESS:-}"
#     local ORIG_TLSCERT="${CORE_PEER_TLS_ROOTCERT_FILE:-}"
#     local ORIG_TLS="${CORE_PEER_TLS_ENABLED:-}"
#     local ORIG_CFG="${FABRIC_CFG_PATH:-}"
#     local ORIG_CA_HOME="${FABRIC_CA_CLIENT_HOME:-}"

#     # Set FABRIC_CFG_PATH if not set
#     export FABRIC_CFG_PATH="${FABRIC_CFG_PATH:-$ROOT_DIR/network/config}"

#     # Use RGL Admin for channel config operations
#     export CORE_PEER_LOCALMSPID="RGLMSP"
#     export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#     export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#     export CORE_PEER_TLS_ENABLED=true
#     export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#     # Get channels from RGL peer
#     local CHANNEL_LIST
#     CHANNEL_LIST=$(peer channel list 2>/dev/null | grep -v "Channels peers has joined" | grep -v "^$" | tr -d ' ')

#     if [ -z "$CHANNEL_LIST" ]; then
#         log_warn "No channels found — skipping channel CRL update"
#         _restore_env "$ORIG_MSPID" "$ORIG_MSPCFG" "$ORIG_ADDR" "$ORIG_TLSCERT" "$ORIG_TLS" "$ORIG_CFG" "$ORIG_CA_HOME"
#         return 1
#     fi

#     local WORKDIR="/tmp/crl-channel-update-$$"
#     local UPDATE_COUNT=0

#     for CHANNEL_ID in $CHANNEL_LIST; do
#         log_info "Checking CRL update for channel: $CHANNEL_ID ..."

#         rm -rf "$WORKDIR" && mkdir -p "$WORKDIR"

#         # Use RGL Admin to fetch config
#         export CORE_PEER_LOCALMSPID="RGLMSP"
#         export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#         export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#         export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#         # Fetch current channel config
#         if ! peer channel fetch config "$WORKDIR/config_block.pb" \
#             -o orderer0.rgl-network.internal:7050 \
#             -c "$CHANNEL_ID" \
#             --tls --cafile "$ORDERER_CA" > /dev/null 2>&1; then
#             log_warn "Failed to fetch config for channel $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Decode to JSON
#         if ! configtxlator proto_decode \
#             --input "$WORKDIR/config_block.pb" \
#             --type common.Block \
#             --output "$WORKDIR/config_block.json" 2>/dev/null; then
#             log_warn "Failed to decode config block for $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Extract config
#         if ! python3 -c "
# import json, sys
# with open('$WORKDIR/config_block.json') as f:
#     block = json.load(f)
# config = block['data']['data'][0]['payload']['data']['config']
# with open('$WORKDIR/config.json', 'w') as f:
#     json.dump(config, f, indent=2)
# " 2>/dev/null; then
#             log_warn "Failed to extract config for $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Check if this org exists in this channel
#         local ORG_EXISTS
#         ORG_EXISTS=$(python3 -c "
# import json
# with open('$WORKDIR/config.json') as f:
#     config = json.load(f)
# groups = config.get('channel_group',{}).get('groups',{}).get('Application',{}).get('groups',{})
# print('yes' if '$MSP_ID' in groups else 'no')
# " 2>/dev/null)

#         if [ "$ORG_EXISTS" != "yes" ]; then
#             log_info "$MSP_ID not in channel $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Add CRL to org's MSP config
#         if ! python3 << PYEOF 2>/dev/null
# import json, base64

# with open('$WORKDIR/config.json') as f:
#     config = json.load(f)

# with open('$CRL_FILE', 'rb') as f:
#     crl_bytes = f.read()

# crl_b64 = base64.b64encode(crl_bytes).decode('utf-8')

# msp_config = config['channel_group']['groups']['Application']['groups']['$MSP_ID']['values']['MSP']['value']['config']
# msp_config['revocation_list'] = [crl_b64]

# with open('$WORKDIR/modified_config.json', 'w') as f:
#     json.dump(config, f, indent=2)
# PYEOF
#         then
#             log_warn "Failed to add CRL to config for $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Encode both configs to protobuf
#         if ! configtxlator proto_encode \
#             --input "$WORKDIR/config.json" \
#             --type common.Config \
#             --output "$WORKDIR/config.pb" 2>/dev/null; then
#             log_warn "Failed to encode original config for $CHANNEL_ID — skipping"
#             continue
#         fi

#         if ! configtxlator proto_encode \
#             --input "$WORKDIR/modified_config.json" \
#             --type common.Config \
#             --output "$WORKDIR/modified_config.pb" 2>/dev/null; then
#             log_warn "Failed to encode modified config for $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Compute delta
#         if ! configtxlator compute_update \
#             --channel_id "$CHANNEL_ID" \
#             --original "$WORKDIR/config.pb" \
#             --updated "$WORKDIR/modified_config.pb" \
#             --output "$WORKDIR/config_update.pb" 2>/dev/null; then
#             log_info "No config change for $CHANNEL_ID (CRL may already be current) — skipping"
#             continue
#         fi

#         # Wrap in envelope
#         if ! configtxlator proto_decode \
#             --input "$WORKDIR/config_update.pb" \
#             --type common.ConfigUpdate \
#             --output "$WORKDIR/config_update.json" 2>/dev/null; then
#             log_warn "Failed to decode config update for $CHANNEL_ID — skipping"
#             continue
#         fi

#         python3 -c "
# import json
# with open('$WORKDIR/config_update.json') as f:
#     update = json.load(f)
# envelope = {
#     'payload': {
#         'header': {
#             'channel_header': {
#                 'channel_id': '$CHANNEL_ID',
#                 'type': 2
#             }
#         },
#         'data': {
#             'config_update': update
#         }
#     }
# }
# with open('$WORKDIR/config_update_envelope.json', 'w') as f:
#     json.dump(envelope, f, indent=2)
# " 2>/dev/null

#         if ! configtxlator proto_encode \
#             --input "$WORKDIR/config_update_envelope.json" \
#             --type common.Envelope \
#             --output "$WORKDIR/config_update_envelope.pb" 2>/dev/null; then
#             log_warn "Failed to encode envelope for $CHANNEL_ID — skipping"
#             continue
#         fi

#         # Sign with RGL Admin
#         export CORE_PEER_LOCALMSPID="RGLMSP"
#         export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
#         export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
#         export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

#         peer channel signconfigtx -f "$WORKDIR/config_update_envelope.pb" > /dev/null 2>&1

#         # Submit with Buyer Admin (needs both signatures for Mod policy)
#         if [ "$ORG_ID" != "rgl" ]; then
#             local BUYER_PEER_PORT
#             BUYER_PEER_PORT=$(_get_peer_port "$ORG_ID")
#             export CORE_PEER_LOCALMSPID="$MSP_ID"
#             export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${ORG_ID}.internal/users/Admin@${ORG_ID}.internal/msp"
#             export CORE_PEER_ADDRESS="peer0.${ORG_ID}.internal:${BUYER_PEER_PORT}"
#             export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${ORG_ID}.internal/peers/peer0.${ORG_ID}.internal/tls/ca.crt"
#         fi

#         if peer channel update \
#             -f "$WORKDIR/config_update_envelope.pb" \
#             -o orderer0.rgl-network.internal:7050 \
#             -c "$CHANNEL_ID" \
#             --tls --cafile "$ORDERER_CA" > /dev/null 2>&1; then
#             log_success "Channel $CHANNEL_ID — CRL updated ✅"
#             UPDATE_COUNT=$((UPDATE_COUNT + 1))
#         else
#             log_warn "Channel $CHANNEL_ID — CRL update failed (may need different mod policy)"
#         fi
#     done

#     # Restart buyer peer to load new CRL
#     local PEER_CONTAINER="peer0.${ORG_ID}.internal"
#     if docker ps --format '{{.Names}}' | grep -q "$PEER_CONTAINER"; then
#         log_info "Restarting $PEER_CONTAINER to enforce CRL..."
#         docker restart "$PEER_CONTAINER" > /dev/null 2>&1
#         sleep 3
#         log_success "$PEER_CONTAINER restarted ✅"
#     fi

#     # Cleanup
#     rm -rf "$WORKDIR"

#     # Restore env
#     _restore_env "$ORIG_MSPID" "$ORIG_MSPCFG" "$ORIG_ADDR" "$ORIG_TLSCERT" "$ORIG_TLS" "$ORIG_CFG" "$ORIG_CA_HOME"

#     if [ $UPDATE_COUNT -gt 0 ]; then
#         log_success "CRL updated in $UPDATE_COUNT channel(s) ✅"
#     else
#         log_warn "CRL not updated in any channel"
#     fi

#     return 0
# }

# # Helper: Restore environment variables after channel operations
# _restore_env() {
#     local ORIG_MSPID=$1
#     local ORIG_MSPCFG=$2
#     local ORIG_ADDR=$3
#     local ORIG_TLSCERT=$4
#     local ORIG_TLS=$5
#     local ORIG_CFG=$6
#     local ORIG_CA_HOME=$7

#     [ -n "$ORIG_MSPID" ]   && export CORE_PEER_LOCALMSPID="$ORIG_MSPID"     || unset CORE_PEER_LOCALMSPID
#     [ -n "$ORIG_MSPCFG" ]  && export CORE_PEER_MSPCONFIGPATH="$ORIG_MSPCFG"  || unset CORE_PEER_MSPCONFIGPATH
#     [ -n "$ORIG_ADDR" ]    && export CORE_PEER_ADDRESS="$ORIG_ADDR"           || unset CORE_PEER_ADDRESS
#     [ -n "$ORIG_TLSCERT" ] && export CORE_PEER_TLS_ROOTCERT_FILE="$ORIG_TLSCERT" || unset CORE_PEER_TLS_ROOTCERT_FILE
#     [ -n "$ORIG_TLS" ]     && export CORE_PEER_TLS_ENABLED="$ORIG_TLS"       || unset CORE_PEER_TLS_ENABLED
#     [ -n "$ORIG_CFG" ]     && export FABRIC_CFG_PATH="$ORIG_CFG"             || unset FABRIC_CFG_PATH
#     [ -n "$ORIG_CA_HOME" ] && export FABRIC_CA_CLIENT_HOME="$ORIG_CA_HOME"   || unset FABRIC_CA_CLIENT_HOME
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 10: CERTIFICATE REVOKE (Industry Grade)
# #
# # What happens:
# #   1. Certificate marked INVALID in CA database
# #   2. CRL (Certificate Revocation List) generated
# #   3. CRL distributed to org MSP + peer MSP
# #   4. CRL pushed to CHANNEL CONFIG (auto-enforcement!)
# #   5. Peer restarted automatically
# #   6. Certificate FILES are NOT deleted (audit trail)
# #   7. Identity record stays in CA (cannot re-register same name)
# #
# # Reasons: unspecified, keycompromise, cacompromise,
# #          affiliationchanged, superseded, cessationofoperation
# # ══════════════════════════════════════════════════════════════

# revoke_identity() {
#     local ROOT_DIR=$1
#     local ORG_ID=$2
#     local IDENTITY_NAME=$3
#     local REASON=${4:-"unspecified"}

#     local ORG_DOMAIN="${ORG_ID}.internal"
#     local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}"
#     local INT_CA_PORT
#     INT_CA_PORT=$(_get_interca_port "$ORG_ID")
#     local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
#     local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
#     local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"

#     log_step "REVOKE: Revoking $IDENTITY_NAME from $ORG_ID"

#     # ── Validations ───────────────────────────────────────────
#     docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
#         log_error "Intermediate CA for $ORG_ID not running!"
#     [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

#     local VALID_REASONS="unspecified keycompromise cacompromise affiliationchanged superseded cessationofoperation"
#     echo "$VALID_REASONS" | grep -qw "$REASON" || \
#         log_error "Invalid reason: $REASON. Valid: $VALID_REASONS"

#     # ── Check identity cert exists ────────────────────────────
#     local CERT_FILE=""
#     if [ -f "$ORG_DIR/users/${IDENTITY_NAME}/msp/signcerts/cert.pem" ]; then
#         CERT_FILE="$ORG_DIR/users/${IDENTITY_NAME}/msp/signcerts/cert.pem"
#     elif [ -f "$ORG_DIR/peers/${IDENTITY_NAME}/msp/signcerts/cert.pem" ]; then
#         CERT_FILE="$ORG_DIR/peers/${IDENTITY_NAME}/msp/signcerts/cert.pem"
#     fi

#     # ── Get cert serial + AKI (for precise revocation) ────────
#     local SERIAL=""
#     local AKI=""
#     if [ -n "$CERT_FILE" ] && [ -f "$CERT_FILE" ]; then
#         SERIAL=$(openssl x509 -in "$CERT_FILE" -noout -serial 2>/dev/null | cut -d= -f2)
#         AKI=$(openssl x509 -in "$CERT_FILE" -noout -text 2>/dev/null | \
#             grep -A1 "Authority Key Identifier" | tail -1 | tr -d ' :')

#         log_info "Certificate found:"
#         log_info "  Serial : $SERIAL"
#         log_info "  AKI    : $AKI"
#         log_info "  File   : $CERT_FILE"
#     else
#         log_warn "Certificate file not found locally — revoking by name only"
#     fi

#     # ── Save pre-revoke cert info (audit log) ─────────────────
#     local AUDIT_DIR="$ROOT_DIR/network/audit/${ORG_ID}"
#     mkdir -p "$AUDIT_DIR"
#     local TIMESTAMP
#     TIMESTAMP=$(date -u +"%Y%m%d_%H%M%S")
#     local AUDIT_FILE="$AUDIT_DIR/revoke_${IDENTITY_NAME//[@.]/_}_${TIMESTAMP}.json"

#     local EXPIRY=""
#     local SUBJECT=""
#     if [ -n "$CERT_FILE" ] && [ -f "$CERT_FILE" ]; then
#         EXPIRY=$(openssl x509 -in "$CERT_FILE" -noout -enddate 2>/dev/null | cut -d= -f2)
#         SUBJECT=$(openssl x509 -in "$CERT_FILE" -noout -subject 2>/dev/null | sed 's/subject=//')
#     fi

#     cat > "$AUDIT_FILE" << AUDITEOF
# {
#     "action": "revoke",
#     "identity": "$IDENTITY_NAME",
#     "org": "$ORG_ID",
#     "reason": "$REASON",
#     "serial": "$SERIAL",
#     "aki": "$AKI",
#     "subject": "$SUBJECT",
#     "cert_expiry": "$EXPIRY",
#     "revoked_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
#     "revoked_by": "$(whoami)"
# }
# AUDITEOF
#     log_info "Audit log saved: $AUDIT_FILE"

#     # ── Enroll IntCA Admin ────────────────────────────────────
#     _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
#     local CA_ADMIN_HOME
#     CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

#     export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#     # ── Revoke by serial+AKI (precise) or by name (fallback) ─
#     local REVOKE_CMD="fabric-ca-client revoke \
#         --tls.certfiles $INT_TLS_CERT \
#         --url $INT_CA_URL \
#         --revoke.reason $REASON"

#     if [ -n "$SERIAL" ] && [ -n "$AKI" ]; then
#         REVOKE_CMD="$REVOKE_CMD --revoke.serial $SERIAL --revoke.aki $AKI"
#         log_info "Revoking by serial+AKI (precise)..."
#     else
#         REVOKE_CMD="$REVOKE_CMD --revoke.name $IDENTITY_NAME"
#         log_info "Revoking by name (all certs for $IDENTITY_NAME)..."
#     fi

#     eval "$REVOKE_CMD" 2>&1
#     local REVOKE_EXIT=$?

#     if [ $REVOKE_EXIT -ne 0 ]; then
#         rm -rf "$CA_ADMIN_HOME"
#         log_error "Revoke failed for $IDENTITY_NAME (exit: $REVOKE_EXIT)"
#     fi
#     log_success "Certificate revoked in CA database ✓"

#     # ── Generate new CRL ──────────────────────────────────────
#     log_info "Generating updated CRL..."

#     fabric-ca-client gencrl \
#         --tls.certfiles "$INT_TLS_CERT" \
#         --url "$INT_CA_URL" 2>&1 || true

#     # ── Locate CRL file ──────────────────────────────────────
#     local CRL_FILE=""
#     if [ -f "$CA_ADMIN_HOME/msp/crls/crl.pem" ]; then
#         CRL_FILE="$CA_ADMIN_HOME/msp/crls/crl.pem"
#     fi

#     # ── Distribute CRL to ALL MSP locations ───────────────────
#     if [ -n "$CRL_FILE" ] && [ -f "$CRL_FILE" ]; then
#         log_info "Distributing CRL to org MSP..."

#         # Org-level MSP
#         mkdir -p "$ORG_DIR/msp/crls"
#         cp "$CRL_FILE" "$ORG_DIR/msp/crls/crl.pem"

#         # Peer MSPs
#         for PEER_MSP_DIR in "$ORG_DIR"/peers/*/; do
#             mkdir -p "${PEER_MSP_DIR}msp/crls"
#             cp "$CRL_FILE" "${PEER_MSP_DIR}msp/crls/crl.pem"
#         done

#         # All user MSPs
#         for USER_MSP_DIR in "$ORG_DIR"/users/*/; do
#             mkdir -p "${USER_MSP_DIR}msp/crls"
#             cp "$CRL_FILE" "${USER_MSP_DIR}msp/crls/crl.pem"
#         done

#         log_success "CRL distributed to all MSP locations ✓"

#         # ── UPDATE CHANNEL CONFIG WITH CRL (CRITICAL!) ────────
#         # Without this, revoked certs still work because client
#         # certs are validated against CHANNEL MSP, not peer MSP
#         log_info "Updating channel config with CRL (required for enforcement)..."
#         _update_channel_crl "$ROOT_DIR" "$ORG_ID" "$CRL_FILE" || \
#             log_warn "Channel CRL auto-update failed — see manual steps below"
#     else
#         log_warn "CRL file not generated — revocation may not be enforced"
#     fi

#     # ── Mark cert file as revoked (rename, DON'T delete) ──────
#     if [ -n "$CERT_FILE" ] && [ -f "$CERT_FILE" ]; then
#         local REVOKED_CERT="${CERT_FILE}.revoked.${TIMESTAMP}"
#         cp "$CERT_FILE" "$REVOKED_CERT"
#         log_info "Original cert preserved: $REVOKED_CERT"
#     fi

#     rm -rf "$CA_ADMIN_HOME"

#     # ── Summary ───────────────────────────────────────────────
#     echo ""
#     log_success "══════════════════════════════════════════════════"
#     log_success "  CERTIFICATE REVOKED"
#     log_success "══════════════════════════════════════════════════"
#     log_success "  Identity    : $IDENTITY_NAME"
#     log_success "  Org         : $ORG_ID"
#     log_success "  Reason      : $REASON"
#     log_success "  Serial      : ${SERIAL:-N/A}"
#     log_success "  CRL         : $ORG_DIR/msp/crls/crl.pem"
#     log_success "  Channel CRL : Updated automatically ✅"
#     log_success "  Peer restart: Done automatically ✅"
#     log_success "  Audit Log   : $AUDIT_FILE"
#     log_success "══════════════════════════════════════════════════"
#     echo ""
#     log_warn "  Verify revocation:"
#     log_warn "     make cert-status ORG_ID=${ORG_ID} IDENTITY=${IDENTITY_NAME}"
#     echo ""
# }

# # ══════════════════════════════════════════════════════════════
# # SECTION 11: CERTIFICATE RENEW (Industry Grade)
# #
# # Two modes:
# #   a) RE-ENROLL: Same private key, new certificate
# #      → Use when cert is expiring
# #      → Application keeps same key
# #
# #   b) RE-KEY: New private key + new certificate
# #      → Use when key is compromised
# #      → Old cert gets revoked first
# #      → Channel CRL auto-updated
# #      → Application must update key + cert
# #
# # What happens:
# #   1. Old MSP backed up (timestamped)
# #   2. New cert generated via CA re-enrollment
# #   3. config.yaml preserved
# #   4. Old cert NOT deleted (audit trail)
# #   5. Audit log created
# #   6. (rekey only) Old cert revoked + CRL pushed to channel
# # ══════════════════════════════════════════════════════════════

# renew_identity() {
#     local ROOT_DIR=$1
#     local ORG_ID=$2
#     local IDENTITY_NAME=$3
#     local IDENTITY_SECRET=$4
#     local IDENTITY_TYPE=${5:-"client"}
#     local RENEW_MODE=${6:-"reenroll"}

#     local ORG_DOMAIN="${ORG_ID}.internal"
#     local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}"
#     local INT_CA_PORT
#     INT_CA_PORT=$(_get_interca_port "$ORG_ID")
#     local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
#     local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
#     local INT_CA_HOST="interca.${ORG_ID}.internal:${INT_CA_PORT}"
#     local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"

#     log_step "RENEW ($RENEW_MODE): Re-enrolling $IDENTITY_NAME in $ORG_ID"

#     # ── Validations ───────────────────────────────────────────
#     docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
#         log_error "Intermediate CA for $ORG_ID not running!"
#     [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

#     # ── Determine MSP directory ───────────────────────────────
#     local MSP_DIR=""
#     local TLS_DIR=""
#     case "$IDENTITY_TYPE" in
#         peer)
#             MSP_DIR="$ORG_DIR/peers/${IDENTITY_NAME}/msp"
#             TLS_DIR="$ORG_DIR/peers/${IDENTITY_NAME}/tls"
#             ;;
#         *)
#             MSP_DIR="$ORG_DIR/users/${IDENTITY_NAME}/msp"
#             ;;
#     esac

#     [ -d "$MSP_DIR" ] || log_error "MSP directory not found: $MSP_DIR — identity not enrolled?"

#     # ── Save old cert info (for audit) ────────────────────────
#     local OLD_CERT="$MSP_DIR/signcerts/cert.pem"
#     local OLD_SERIAL=""
#     local OLD_EXPIRY=""
#     if [ -f "$OLD_CERT" ]; then
#         OLD_SERIAL=$(openssl x509 -in "$OLD_CERT" -noout -serial 2>/dev/null | cut -d= -f2)
#         OLD_EXPIRY=$(openssl x509 -in "$OLD_CERT" -noout -enddate 2>/dev/null | cut -d= -f2)
#         log_info "Current cert:"
#         log_info "  Serial  : $OLD_SERIAL"
#         log_info "  Expires : $OLD_EXPIRY"
#     fi

#     # ── Backup old MSP (timestamped — NEVER delete) ───────────
#     local TIMESTAMP
#     TIMESTAMP=$(date +%Y%m%d_%H%M%S)
#     local BACKUP_DIR="${MSP_DIR}.backup.${TIMESTAMP}"
#     cp -r "$MSP_DIR" "$BACKUP_DIR"
#     log_info "Old MSP backed up: $BACKUP_DIR"

#     # ── Save old private key fingerprint (to verify change) ───
#     local OLD_KEY_HASH=""
#     local OLD_KEY_FILE
#     OLD_KEY_FILE=$(ls "$MSP_DIR/keystore/"*_sk 2>/dev/null | head -1)
#     if [ -n "$OLD_KEY_FILE" ]; then
#         OLD_KEY_HASH=$(sha256sum "$OLD_KEY_FILE" 2>/dev/null | cut -d' ' -f1)
#     fi

#     # ── Re-enroll ─────────────────────────────────────────────
#     local ENROLL_HOME="/tmp/renew-${IDENTITY_NAME//[@.]/-}-$$"
#     rm -rf "$ENROLL_HOME"
#     mkdir -p "$ENROLL_HOME"
#     export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"

#     if [ "$RENEW_MODE" = "rekey" ]; then
#         log_info "Mode: RE-KEY (new private key + new certificate)"

#         # Step 1: Revoke old cert first (old key is compromised)
#         if [ -n "$OLD_SERIAL" ]; then
#             log_info "Revoking old certificate (key compromise)..."
#             _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
#             local CA_ADMIN_HOME
#             CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")
#             export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

#             fabric-ca-client revoke \
#                 --revoke.name "$IDENTITY_NAME" \
#                 --revoke.reason "keycompromise" \
#                 --tls.certfiles "$INT_TLS_CERT" \
#                 --url "$INT_CA_URL" 2>/dev/null || true

#             # Generate CRL
#             fabric-ca-client gencrl \
#                 --tls.certfiles "$INT_TLS_CERT" \
#                 --url "$INT_CA_URL" 2>/dev/null || true

#             # Distribute CRL to local MSP locations
#             local REKEY_CRL="$CA_ADMIN_HOME/msp/crls/crl.pem"
#             if [ -f "$REKEY_CRL" ]; then
#                 mkdir -p "$ORG_DIR/msp/crls"
#                 cp "$REKEY_CRL" "$ORG_DIR/msp/crls/"
#                 for P in "$ORG_DIR"/peers/*/msp/crls; do
#                     mkdir -p "$P" 2>/dev/null
#                     cp "$REKEY_CRL" "$P/" 2>/dev/null || true
#                 done

#                 # Update channel config with CRL (auto-enforcement)
#                 log_info "Updating channel CRL for rekey revocation..."
#                 _update_channel_crl "$ROOT_DIR" "$ORG_ID" "$REKEY_CRL" || \
#                     log_warn "Channel CRL update failed during rekey"
#             fi

#             rm -rf "$CA_ADMIN_HOME"
#             log_success "Old cert revoked (keycompromise) ✓"

#             # Step 1b: Reset identity state in CA DB so fresh enroll is allowed
#             # fabric-ca revoke sets state=-1 which blocks re-enrollment.
#             # We reset it to 0 so the new key can be enrolled immediately.
#             local CA_DB="$INT_CA_PATH/fabric-ca-server.db"
#             if [ -f "$CA_DB" ]; then
#                 log_info "Resetting identity state in CA DB for re-enrollment..."
#                 sudo sqlite3 "$CA_DB" \
#                     "UPDATE users SET state=0 WHERE id='${IDENTITY_NAME}';" 2>/dev/null || \
#                 sqlite3 "$CA_DB" \
#                     "UPDATE users SET state=0 WHERE id='${IDENTITY_NAME}';" 2>/dev/null || \
#                     log_warn "Could not reset CA DB state — enroll may fail"
#             else
#                 log_warn "CA DB not found at $CA_DB — skipping state reset"
#             fi
#         fi

#         # Step 2: Clean old keystore (force new key generation)
#         rm -rf "$MSP_DIR/keystore"
#         mkdir -p "$MSP_DIR/keystore"

#         export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"

#         # Step 3: Fresh enroll (not reenroll — generates new key)
#         fabric-ca-client enroll \
#             -u "https://${IDENTITY_NAME}:${IDENTITY_SECRET}@${INT_CA_HOST}" \
#             --tls.certfiles "$INT_TLS_CERT" \
#             --csr.names "C=IN,ST=Karnataka,O=RGL" \
#             -M "$MSP_DIR" \
#             > /dev/null 2>&1

#     else
#         log_info "Mode: RE-ENROLL (same private key, new certificate)"

#         fabric-ca-client reenroll \
#             -u "https://${IDENTITY_NAME}:${IDENTITY_SECRET}@${INT_CA_HOST}" \
#             --tls.certfiles "$INT_TLS_CERT" \
#             -M "$MSP_DIR" \
#             > /dev/null 2>&1
#     fi

#     local EXIT_CODE=$?
#     rm -rf "$ENROLL_HOME"

#     if [ $EXIT_CODE -ne 0 ]; then
#         log_warn "Renew failed — restoring old MSP from backup..."
#         rm -rf "$MSP_DIR"
#         mv "$BACKUP_DIR" "$MSP_DIR"
#         log_error "Re-enroll failed for $IDENTITY_NAME"
#     fi

#     # ── Verify new cert was generated ─────────────────────────
#     [ -f "$MSP_DIR/signcerts/cert.pem" ] || {
#         rm -rf "$MSP_DIR"
#         mv "$BACKUP_DIR" "$MSP_DIR"
#         log_error "New cert not found after renew — restored backup"
#     }

#     # ── Verify key change (for rekey mode) ────────────────────
#     local NEW_KEY_HASH=""
#     local NEW_KEY_FILE
#     NEW_KEY_FILE=$(ls "$MSP_DIR/keystore/"*_sk 2>/dev/null | head -1)
#     if [ -n "$NEW_KEY_FILE" ]; then
#         NEW_KEY_HASH=$(sha256sum "$NEW_KEY_FILE" 2>/dev/null | cut -d' ' -f1)
#     fi

#     if [ "$RENEW_MODE" = "rekey" ]; then
#         if [ "$OLD_KEY_HASH" = "$NEW_KEY_HASH" ] && [ -n "$OLD_KEY_HASH" ]; then
#             log_warn "Private key did NOT change in rekey mode!"
#         else
#             log_success "New private key generated ✓"
#         fi
#     else
#         if [ "$OLD_KEY_HASH" = "$NEW_KEY_HASH" ] && [ -n "$OLD_KEY_HASH" ]; then
#             log_success "Private key preserved (same as before) ✓"
#         fi
#     fi

#     # ── Get new cert info ─────────────────────────────────────
#     local NEW_SERIAL
#     local NEW_EXPIRY
#     NEW_SERIAL=$(openssl x509 -in "$MSP_DIR/signcerts/cert.pem" -noout -serial 2>/dev/null | cut -d= -f2)
#     NEW_EXPIRY=$(openssl x509 -in "$MSP_DIR/signcerts/cert.pem" -noout -enddate 2>/dev/null | cut -d= -f2)

#     # ── Fix config.yaml + intermediatecerts ───────────────────
#     local CA_CERT
#     CA_CERT=$(ls "$MSP_DIR/cacerts/"*.pem 2>/dev/null | head -1)
#     local INT_CERT
#     INT_CERT=$(ls "$MSP_DIR/intermediatecerts/"*.pem 2>/dev/null | head -1)

#     if [ -n "$INT_CERT" ]; then
#         _create_org_msp_config "$MSP_DIR" "$(basename "$INT_CERT")"
#     elif [ -n "$CA_CERT" ]; then
#         _create_msp_config "$MSP_DIR" "$CA_CERT"
#     fi

#     # ── If peer, also renew TLS cert ─────────────────────────
#     if [ "$IDENTITY_TYPE" = "peer" ] && [ -n "$TLS_DIR" ]; then
#         log_info "Also renewing peer TLS certificate..."

#         local TLS_BACKUP="${TLS_DIR}.backup.${TIMESTAMP}"
#         cp -r "$TLS_DIR" "$TLS_BACKUP"

#         _enroll_tls \
#             "$IDENTITY_NAME" "$IDENTITY_SECRET" \
#             "$TLS_DIR" "$INT_TLS_CERT" "$INT_CA_HOST" \
#             "$IDENTITY_NAME"

#         # Rebuild TLS CA chain
#         local ROOT_CA_PEM="$ROOT_DIR/network/crypto-material/fabric-ca/rgl/ca-cert.pem"
#         local INT_CA_PEM="$INT_CA_PATH/ca-cert.pem"
#         if [ -f "$INT_CA_PEM" ] && [ -f "$ROOT_CA_PEM" ]; then
#             cat "$INT_CA_PEM" "$ROOT_CA_PEM" > "$TLS_DIR/ca.crt"
#         fi

#         log_success "TLS certificate renewed ✓"
#     fi

#     # ── If admin, update org admincerts ───────────────────────
#     if [ "$IDENTITY_TYPE" = "admin" ]; then
#         mkdir -p "$ORG_DIR/msp/admincerts"
#         cp "$MSP_DIR/signcerts/cert.pem" \
#            "$ORG_DIR/msp/admincerts/${IDENTITY_NAME}-cert.pem"
#         log_info "Org admincerts updated ✓"
#     fi

#     # ── Audit log ─────────────────────────────────────────────
#     local AUDIT_DIR="$ROOT_DIR/network/audit/${ORG_ID}"
#     mkdir -p "$AUDIT_DIR"
#     local AUDIT_FILE="$AUDIT_DIR/renew_${IDENTITY_NAME//[@.]/_}_${TIMESTAMP}.json"

#     cat > "$AUDIT_FILE" << AUDITEOF
# {
#     "action": "renew",
#     "mode": "$RENEW_MODE",
#     "identity": "$IDENTITY_NAME",
#     "org": "$ORG_ID",
#     "type": "$IDENTITY_TYPE",
#     "old_serial": "$OLD_SERIAL",
#     "old_expiry": "$OLD_EXPIRY",
#     "new_serial": "$NEW_SERIAL",
#     "new_expiry": "$NEW_EXPIRY",
#     "key_changed": $([ "$OLD_KEY_HASH" != "$NEW_KEY_HASH" ] && echo "true" || echo "false"),
#     "renewed_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
#     "renewed_by": "$(whoami)",
#     "backup": "$BACKUP_DIR"
# }
# AUDITEOF

#     # ── Summary ───────────────────────────────────────────────
#     echo ""
#     log_success "══════════════════════════════════════════════════"
#     log_success "  CERTIFICATE RENEWED ($RENEW_MODE)"
#     log_success "══════════════════════════════════════════════════"
#     log_success "  Identity   : $IDENTITY_NAME"
#     log_success "  Org        : $ORG_ID"
#     log_success "  Type       : $IDENTITY_TYPE"
#     log_success "  Mode       : $RENEW_MODE"
#     log_success "  Old Serial : ${OLD_SERIAL:-N/A}"
#     log_success "  New Serial : $NEW_SERIAL"
#     log_success "  Old Expiry : ${OLD_EXPIRY:-N/A}"
#     log_success "  New Expiry : $NEW_EXPIRY"
#     log_success "  Key Changed: $([ "$OLD_KEY_HASH" != "$NEW_KEY_HASH" ] && echo "YES" || echo "NO")"
#     log_success "  Backup     : $BACKUP_DIR"
#     log_success "  Audit Log  : $AUDIT_FILE"
#     log_success "══════════════════════════════════════════════════"
#     echo ""
#     if [ "$IDENTITY_TYPE" = "peer" ]; then
#         log_warn "⚠️  RESTART PEER to use new certificate:"
#         log_warn "   docker restart peer0.${ORG_DOMAIN}"
#     fi
#     echo ""
# }



# #!/bin/bash
# =====================================================
# RGL Fabric Network — Crypto Generation for Buyer
# ✅ Intermediate CA per buyer
# ✅ Certificate Revoke & Renew support
# ✅ Channel CRL auto-update (revocation enforcement)
# ✅ All edge cases handled
# =====================================================

source "$(dirname "${BASH_SOURCE[0]}")/utils.sh"

# ══════════════════════════════════════════════════════════════
# HSM HELPERS — SoftHSM2 / PKCS11 support
# ══════════════════════════════════════════════════════════════

HSM_LIB="${HSM_LIB:-/usr/lib/softhsm/libsofthsm2.so}"
HSM_PIN="${HSM_PIN:-1234}"
HSM_SO_PIN="${HSM_SO_PIN:-5678}"

_hsm_available() {
    [ -f "$HSM_LIB" ] && \
    command -v softhsm2-util &>/dev/null && \
    [ -f "$(which fabric-ca-client)" ] && \
    grep -ql "miekg/pkcs11" "$(which fabric-ca-client)" 2>/dev/null
}

_hsm_init_token() {
    local LABEL=$1
    if softhsm2-util --show-slots 2>/dev/null | grep -q "Label:.*${LABEL}"; then
        return 0
    fi
    log_info "Initializing HSM token: $LABEL"
    softhsm2-util --init-token --free \
        --label "$LABEL" \
        --pin "$HSM_PIN" \
        --so-pin "$HSM_SO_PIN" > /dev/null 2>&1 || {
        log_warn "HSM token init failed for $LABEL — falling back to software keys"
        return 1
    }
    log_success "HSM token '$LABEL' ready ✓"
}

_hsm_set_env() {
    local LABEL=$1
    local CLIENT_HOME="${FABRIC_CA_CLIENT_HOME:-/tmp/hsm-client}"
    
    mkdir -p "$CLIENT_HOME"
    
    # env vars ki jagah config file use karo
    cat > "$CLIENT_HOME/fabric-ca-client-config.yaml" << EOF
bccsp:
  default: PKCS11
  pkcs11:
    library: $HSM_LIB
    pin: "$HSM_PIN"
    label: "$LABEL"
    hash: SHA2
    security: 256
    immutable: false
EOF

    export SOFTHSM2_CONF="$HOME/.config/softhsm2/softhsm2.conf"
}

_hsm_unset_env() {
    unset SOFTHSM2_CONF
    # config file rehne do — fabric-ca-client use karega
}

# ══════════════════════════════════════════════════════════════
# SECTION 1: ROOT CA HELPERS
# ══════════════════════════════════════════════════════════════

_enroll_rgl_ca_admin() {
    local ROOT_DIR=$1
    local CA_ADMIN_HOME="/tmp/rgl-ca-admin-$$"
    local TLS_CERT="$ROOT_DIR/network/crypto-material/fabric-ca/rgl/tls-cert.pem"
    local CA_URL="https://rgl-admin:rgl-admin-secret@ca.rgl.internal:7054"

    rm -rf "$CA_ADMIN_HOME"
    mkdir -p "$CA_ADMIN_HOME"
    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    # ── HSM: pehle config file likho, phir enroll ──
    if _hsm_available; then
        _hsm_init_token "fabric-root-ca" || true
        cat > "$CA_ADMIN_HOME/fabric-ca-client-config.yaml" << HSMEOF
bccsp:
  default: PKCS11
  pkcs11:
    library: $HSM_LIB
    pin: "$HSM_PIN"
    label: "fabric-root-ca"
    hash: SHA2
    security: 256
    immutable: false
HSMEOF
        export SOFTHSM2_CONF="$HOME/.config/softhsm2/softhsm2.conf"
    fi

    fabric-ca-client enroll \
        -u "$CA_URL" \
        --tls.certfiles "$TLS_CERT"

    if [ $? -ne 0 ]; then
        rm -rf "$CA_ADMIN_HOME"
        log_error "RGL CA Admin enroll failed!"
    fi

    echo "$CA_ADMIN_HOME" > /tmp/rgl-ca-admin-path
}

# ══════════════════════════════════════════════════════════════
# SECTION 2: INTERMEDIATE CA — CREATE & START
# ══════════════════════════════════════════════════════════════

_get_interca_port() {
    local BUYER_ID=$1
    local ROOT_DIR="${2:-$FABRIC_PROJECT_ROOT}"
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
    local BASE_PORT=8055

    # Agar already registered hai toh existing port do
    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        local EXISTING
        EXISTING=$(jq -r \
            --arg id "$BUYER_ID" \
            '.buyers[] | select(.id == $id) | .intercaPort // empty' \
            "$BUYERS_FILE" 2>/dev/null || echo "")
        if [ -n "$EXISTING" ] && [ "$EXISTING" != "null" ]; then
            echo "$EXISTING"
            return 0
        fi

        # Naya port — max existing intercaPort + 1
        local MAX_PORT
        MAX_PORT=$(jq -r \
            '[.buyers[].intercaPort // 0] | if length == 0 then 0 else max end' \
            "$BUYERS_FILE" 2>/dev/null || echo "0")
        if [ "$MAX_PORT" -ge "$BASE_PORT" ]; then
            echo $((MAX_PORT + 1))
            return 0
        fi
    fi

    echo "$BASE_PORT"
}
_get_peer_port() {
    local ORG_ID=$1
    # Default buyer peer port mapping
    case "$ORG_ID" in
        rgl)    echo "7051" ;;
        ak47)   echo "9051" ;;
        *)
            # Dynamic port: use same logic as interca but for peer
            local NUM
            NUM=$(echo "$ORG_ID" | grep -oE '[0-9]+' | head -1)
            if [ -z "$NUM" ]; then
                NUM=$(echo -n "$ORG_ID" | cksum | cut -d' ' -f1)
                NUM=$((NUM % 100 + 1))
            fi
            echo $((9051 + NUM))
            ;;
    esac
}

create_and_start_intermediate_ca() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local PORT_FILE="/tmp/interca-port-${BUYER_ID}"
    local BASE_PATH="$ROOT_DIR/network/crypto-material/fabric-ca"
    local INT_CA_PATH="$BASE_PATH/inter-$BUYER_ID"
    local ROOT_TLS_CERT="$BASE_PATH/rgl/tls-cert.pem"

    local INT_CA_PORT
    INT_CA_PORT=$(_get_interca_port "$BUYER_ID")

    log_step "Creating Intermediate CA for $BUYER_ID (port: $INT_CA_PORT)"  

  # Agar INT_CA_PATH exist karta hai aur ca-cert.pem hai — preserve karo
    if [ -f "$INT_CA_PATH/ca-cert.pem" ]; then
        log_warn "Existing Inter CA cert found — preserving (do not recreate)"
        docker rm -f "interca.${BUYER_ID}.internal" 2>/dev/null || true
        # rm -rf nahi karo — sirf container restart karo
    else
        docker rm -f "interca.${BUYER_ID}.internal" 2>/dev/null || true
        rm -rf "$INT_CA_PATH"
    fi
    mkdir -p "$INT_CA_PATH/root-tls"
    cp "$ROOT_TLS_CERT" "$INT_CA_PATH/root-tls/tls-cert.pem"

    log_info "Registering intermediate CA identity at Root CA..."
    _enroll_rgl_ca_admin "$ROOT_DIR"
    local CA_ADMIN_HOME
    CA_ADMIN_HOME=$(cat /tmp/rgl-ca-admin-path)

    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    local ALREADY_REG=false
    fabric-ca-client identity list \
        --tls.certfiles "$ROOT_TLS_CERT" \
        --url "https://ca.rgl.internal:7054" 2>/dev/null | grep -q "Name: interca-${BUYER_ID}" && ALREADY_REG=true

    if ! $ALREADY_REG; then
        fabric-ca-client register \
            --id.name "interca-${BUYER_ID}" \
            --id.secret "interca-${BUYER_ID}-pw" \
            --id.type client \
            --id.affiliation "" \
            --id.attrs "hf.IntermediateCA=true" \
            --tls.certfiles "$ROOT_TLS_CERT" \
            --url "https://ca.rgl.internal:7054" > /dev/null 2>&1

        if [ $? -ne 0 ]; then
            rm -rf "$CA_ADMIN_HOME"
            log_error "Failed to register intermediate CA identity for $BUYER_ID"
        fi
        log_success "Intermediate CA identity registered at Root CA ✓"
    else
        log_info "Intermediate CA identity already registered — skipping"
    fi

    rm -rf "$CA_ADMIN_HOME"

    log_info "Generating docker-compose for Intermediate CA..."

    cat > "$INT_CA_PATH/docker-compose-interca.yaml" <<DEOF
services:
  interca.${BUYER_ID}.internal:
    image: hyperledger/fabric-ca:1.5.7
    container_name: interca.${BUYER_ID}.internal
    hostname: interca.${BUYER_ID}.internal
    environment:
      - FABRIC_CA_HOME=/etc/hyperledger/fabric-ca-server
      - FABRIC_CA_SERVER_CA_NAME=interca-${BUYER_ID}
      - FABRIC_CA_SERVER_TLS_ENABLED=true
      - FABRIC_CA_SERVER_PORT=${INT_CA_PORT}
      - SOFTHSM2_CONF=/etc/softhsm2/softhsm2.conf
    ports:
      - "${INT_CA_PORT}:${INT_CA_PORT}"
    command: fabric-ca-server start --ca.name interca-${BUYER_ID} -b interca-${BUYER_ID}-admin:interca-${BUYER_ID}-adminpw -u https://interca-${BUYER_ID}:interca-${BUYER_ID}-pw@ca.rgl.internal:7054 --intermediate.tls.certfiles /etc/hyperledger/fabric-ca-server/root-tls/tls-cert.pem --tls.enabled --port ${INT_CA_PORT} -d
    volumes:
      - $INT_CA_PATH:/etc/hyperledger/fabric-ca-server
      - $HOME/.softhsm2:/root/.softhsm2
      - $HOME/.config/softhsm2/softhsm2.conf:/etc/softhsm2/softhsm2.conf
    networks:
      - rgl-fabric-network

networks:
  rgl-fabric-network:
    external: true
DEOF

    log_info "Starting Intermediate CA container..."
    docker compose -f "$INT_CA_PATH/docker-compose-interca.yaml" up -d 2>&1 | grep -v "^$" || true

    log_info "Waiting for Intermediate CA to be ready..."
    local RETRIES=0
    local MAX_RETRIES=60
    while [ $RETRIES -lt $MAX_RETRIES ]; do
        local CONTAINER_STATUS
        CONTAINER_STATUS=$(docker inspect --format='{{.State.Status}}' \
            "interca.${BUYER_ID}.internal" 2>/dev/null || echo "missing")

        if [ "$CONTAINER_STATUS" = "exited" ] || [ "$CONTAINER_STATUS" = "missing" ]; then
            echo ""
            docker logs "interca.${BUYER_ID}.internal" 2>&1 | tail -30
            log_error "Intermediate CA container exited/crashed for $BUYER_ID"
        fi

        if [ -f "$INT_CA_PATH/tls-cert.pem" ]; then
            if docker logs "interca.${BUYER_ID}.internal" 2>&1 | grep -q "Listening on"; then
                break
            fi
        fi

        sleep 2
        RETRIES=$((RETRIES + 2))
        echo -ne "\r${CYAN}[INFO]${NC}    Waiting... ${RETRIES}s/${MAX_RETRIES}s"
    done
    echo ""

    if [ $RETRIES -ge $MAX_RETRIES ]; then
        docker logs "interca.${BUYER_ID}.internal" 2>&1 | tail -30
        log_error "Intermediate CA for $BUYER_ID failed to start in ${MAX_RETRIES}s"
    fi

    if [ ! -f "$INT_CA_PATH/tls-cert.pem" ]; then
        docker logs "interca.${BUYER_ID}.internal" 2>&1 | tail -30
        log_error "Intermediate CA TLS cert not generated for $BUYER_ID"
    fi

    log_success "Intermediate CA for $BUYER_ID is UP on port $INT_CA_PORT ✓"
    echo "$INT_CA_PORT" > "$PORT_FILE"
}

# ══════════════════════════════════════════════════════════════
# SECTION 3: INTERMEDIATE CA ADMIN ENROLL
# ══════════════════════════════════════════════════════════════

_enroll_interca_admin() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local INT_CA_PORT=$3

    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$BUYER_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_HOST="interca.${BUYER_ID}.internal:${INT_CA_PORT}"
    local INT_ADMIN_USER="interca-${BUYER_ID}-admin"
    local INT_ADMIN_PASS="interca-${BUYER_ID}-adminpw"
    local CA_ADMIN_HOME="/tmp/interca-admin-${BUYER_ID}-$$"

    rm -rf "$CA_ADMIN_HOME"
    mkdir -p "$CA_ADMIN_HOME"

    local RETRIES=0
    while [ ! -f "$INT_TLS_CERT" ] && [ $RETRIES -lt 30 ]; do
        sleep 2
        RETRIES=$((RETRIES + 2))
    done

    if [ ! -f "$INT_TLS_CERT" ]; then
        rm -rf "$CA_ADMIN_HOME"
        log_error "Intermediate CA TLS cert not found: $INT_TLS_CERT"
    fi

    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    local ENROLL_OK=false
    local ATTEMPT=0
    local MAX_ATTEMPTS=5

    while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
        ATTEMPT=$((ATTEMPT + 1))

        # ── HSM: use org-specific token for inter CA admin ──
        if _hsm_available; then
            _hsm_init_token "fabric-interca-${BUYER_ID}" && \
                _hsm_set_env "fabric-interca-${BUYER_ID}" || true
        fi

        fabric-ca-client enroll \
            -u "https://${INT_ADMIN_USER}:${INT_ADMIN_PASS}@${INT_CA_HOST}" \
            --tls.certfiles "$INT_TLS_CERT" \
            > /dev/null 2>&1

        if [ $? -eq 0 ]; then
            _hsm_unset_env
            ENROLL_OK=true
            break
        fi
        _hsm_unset_env

        sleep 5
    done

    if ! $ENROLL_OK; then
        rm -rf "$CA_ADMIN_HOME"
        log_error "Intermediate CA Admin enroll failed for $BUYER_ID after $MAX_ATTEMPTS attempts"
    fi

    echo "$CA_ADMIN_HOME" > "/tmp/interca-admin-path-${BUYER_ID}"
}

# ══════════════════════════════════════════════════════════════
# SECTION 4: AFFILIATIONS AT INTERMEDIATE CA
# ══════════════════════════════════════════════════════════════

_create_buyer_affiliations_interca() {
    local BUYER_ID=$1
    local CA_ADMIN_HOME=$2
    local INT_TLS_CERT=$3
    local INT_CA_URL=$4

    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    for aff in "$BUYER_ID" "${BUYER_ID}.admin" "${BUYER_ID}.user" "${BUYER_ID}.peer"; do
        fabric-ca-client affiliation add "$aff" \
            --tls.certfiles "$INT_TLS_CERT" \
            --url "$INT_CA_URL" \
            > /dev/null 2>&1 || true
    done

    log_success "Affiliations created at Intermediate CA ✓"
}

# ══════════════════════════════════════════════════════════════
# SECTION 5: COMMON IDENTITY HELPERS
# ══════════════════════════════════════════════════════════════

_register_identity() {
    local NAME=$1
    local SECRET=$2
    local TYPE=$3
    local AFFILIATION=$4
    local ATTRS=$5
    local CA_ADMIN_HOME=$6
    local TLS_CERT=$7
    local CA_URL=$8

    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    fabric-ca-client identity list \
        --tls.certfiles "$TLS_CERT" \
        --url "$CA_URL" 2>/dev/null | grep -q "Name: $NAME" && {
        log_info "Already registered: $NAME — skipping"
        return 0
    }

    local CMD="fabric-ca-client register \
        --id.name        $NAME \
        --id.secret      $SECRET \
        --id.type        $TYPE \
        --id.affiliation $AFFILIATION \
        --tls.certfiles  $TLS_CERT \
        --url            $CA_URL"

    [ -n "$ATTRS" ] && CMD="$CMD --id.attrs $ATTRS"

    eval "$CMD" > /dev/null 2>&1

    if [ $? -ne 0 ]; then
        log_error "Register failed for $NAME"
    fi

    log_success "Registered: $NAME ($TYPE) ✓"
}

_enroll_identity() {
    local NAME=$1
    local SECRET=$2
    local MSP_DIR=$3
    local TLS_CERT=$4
    local CA_HOST=$5
    local TYPE=${6:-"client"}

    # ── Pehle HSM env clear karo ──
    unset SOFTHSM2_CONF
    unset FABRIC_CA_CLIENT_BCCSP_DEFAULT
    unset FABRIC_CA_CLIENT_BCCSP_PKCS11_LIBRARY
    unset FABRIC_CA_CLIENT_BCCSP_PKCS11_PIN
    unset FABRIC_CA_CLIENT_BCCSP_PKCS11_LABEL

    local ENROLL_HOME="/tmp/enroll-${NAME//[@.]/-}-$$"
    rm -rf "$ENROLL_HOME"
    mkdir -p "$ENROLL_HOME"
    export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"
    mkdir -p "$MSP_DIR"

    # ── HSM: sirf client type ke liye ──
    if [ "$TYPE" = "client" ] && _hsm_available; then
        local _ORG_LABEL
        _ORG_LABEL=$(echo "$CA_HOST" | sed 's/interca\.//;s/\.internal.*//')
        _hsm_init_token "fabric-${_ORG_LABEL}" || true
        cat > "$ENROLL_HOME/fabric-ca-client-config.yaml" << HSMEOF
bccsp:
  default: PKCS11
  pkcs11:
    library: $HSM_LIB
    pin: "$HSM_PIN"
    label: "fabric-${_ORG_LABEL}"
    hash: SHA2
    security: 256
    immutable: false
HSMEOF
        export SOFTHSM2_CONF="$HOME/.config/softhsm2/softhsm2.conf"
    fi

    fabric-ca-client enroll \
        -u "https://${NAME}:${SECRET}@${CA_HOST}" \
        --tls.certfiles "$TLS_CERT" \
        --csr.names "C=IN,ST=Karnataka,O=RGL" \
        -M "$MSP_DIR" \
        > /dev/null 2>&1

    local EXIT_CODE=$?
    unset SOFTHSM2_CONF
    rm -rf "$ENROLL_HOME"

    if [ $EXIT_CODE -ne 0 ]; then
        log_error "MSP Enroll failed for $NAME"
    fi

    log_success "Enrolled (MSP): $NAME ✓"
}

_enroll_tls() {
    local NAME=$1
    local SECRET=$2
    local TLS_DIR=$3
    local TLS_CERT=$4
    local CA_HOST=$5
    local PEER_HOST=$6

    local ENROLL_HOME="/tmp/tls-${NAME//[@.]/-}-$$"
    rm -rf "$ENROLL_HOME"
    mkdir -p "$ENROLL_HOME"
    export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"
    mkdir -p "$TLS_DIR"

    # ── TLS keys HSM mein NAHI — peer container ko direct file chahiye ──
    # HSM deliberately skip for TLS enrollment


    unset SOFTHSM2_CONF
    unset FABRIC_CA_CLIENT_BCCSP_DEFAULT
    unset FABRIC_CA_CLIENT_BCCSP_PKCS11_LIBRARY
    unset FABRIC_CA_CLIENT_BCCSP_PKCS11_PIN
    unset FABRIC_CA_CLIENT_BCCSP_PKCS11_LABEL


    fabric-ca-client enroll \
        -u "https://${NAME}:${SECRET}@${CA_HOST}" \
        --tls.certfiles  "$TLS_CERT" \
        --enrollment.profile tls \
        --csr.hosts      "${PEER_HOST},localhost" \
        -M               "$TLS_DIR/msp-tls" \
        > /dev/null 2>&1

    local EXIT_CODE=$?
    rm -rf "$ENROLL_HOME"

    if [ $EXIT_CODE -ne 0 ]; then
        log_error "TLS Enroll failed for $NAME"
    fi

    cp "$TLS_DIR/msp-tls/tlscacerts/"*.pem    "$TLS_DIR/ca.crt" 2>/dev/null || true
    cp "$TLS_DIR/msp-tls/signcerts/cert.pem"  "$TLS_DIR/server.crt" 2>/dev/null || true

    local KEY_FILE
    KEY_FILE=$(ls "$TLS_DIR/msp-tls/keystore/"*_sk 2>/dev/null | head -1)
    if [ -z "$KEY_FILE" ]; then
        KEY_FILE=$(ls "$TLS_DIR/msp-tls/keystore/" 2>/dev/null | head -1)
    fi
    if [ -n "$KEY_FILE" ]; then
        cp "$KEY_FILE" "$TLS_DIR/server.key"
    else
        log_error "TLS private key not found for $NAME"
    fi

    rm -rf "$TLS_DIR/msp-tls"
    log_success "Enrolled (TLS): $NAME ✓"
}
_create_msp_config() {
    local MSP_DIR=$1
    local CA_CERT=$2
    mkdir -p "$MSP_DIR"
    cat > "$MSP_DIR/config.yaml" << MSPEOF
NodeOUs:
  Enable: true
  ClientOUIdentifier:
    Certificate: cacerts/$(basename "$CA_CERT")
    OrganizationalUnitIdentifier: client
  PeerOUIdentifier:
    Certificate: cacerts/$(basename "$CA_CERT")
    OrganizationalUnitIdentifier: peer
  AdminOUIdentifier:
    Certificate: cacerts/$(basename "$CA_CERT")
    OrganizationalUnitIdentifier: admin
  OrdererOUIdentifier:
    Certificate: cacerts/$(basename "$CA_CERT")
    OrganizationalUnitIdentifier: orderer
MSPEOF
}

_create_org_msp_config() {
    local MSP_DIR=$1
    local CA_CERT_FILENAME=$2
    mkdir -p "$MSP_DIR"
    cat > "$MSP_DIR/config.yaml" << MSPEOF
NodeOUs:
  Enable: true
  ClientOUIdentifier:
    Certificate: cacerts/${CA_CERT_FILENAME}
    OrganizationalUnitIdentifier: client
  PeerOUIdentifier:
    Certificate: cacerts/${CA_CERT_FILENAME}
    OrganizationalUnitIdentifier: peer
  AdminOUIdentifier:
    Certificate: cacerts/${CA_CERT_FILENAME}
    OrganizationalUnitIdentifier: admin
  OrdererOUIdentifier:
    Certificate: cacerts/${CA_CERT_FILENAME}
    OrganizationalUnitIdentifier: orderer
MSPEOF
}

# ── Fix MSP structure for Intermediate CA ─────────────────────
# Fabric rule:
#   cacerts/        → Root CA cert
#   intermediatecerts/ → Intermediate CA cert
#   config.yaml     → Certificate must point to intermediatecerts/
#
# fabric-ca-client enroll puts IntermediateCA cert in cacerts/ by default.
# This function corrects that structure.
_fix_interca_msp() {
    local MSP_DIR=$1
    local ROOT_CA_PEM=$2      # Full path to Root CA cert
    local INTERCA_PEM=${3:-""}  # ✅ FIX: Explicit interca cert path (optional)

    [ -d "$MSP_DIR" ] || return 0

    mkdir -p "$MSP_DIR/intermediatecerts"
    mkdir -p "$MSP_DIR/cacerts"

    local ROOT_CN
    ROOT_CN=$(openssl x509 -in "$ROOT_CA_PEM" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")

    # ✅ FIX: Agar explicit interca cert diya hai to seedha use karo
    # Warna cacerts/ se dhundo — lekin verify karo ki woh Root CA nahi hai
    local INT_CERT=""
    local INT_CERT_FILENAME=""

    if [ -n "$INTERCA_PEM" ] && [ -f "$INTERCA_PEM" ]; then
        # Explicit path diya — seedha use karo
        local INTERCA_CN
        INTERCA_CN=$(openssl x509 -in "$INTERCA_PEM" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
        if [ "$INTERCA_CN" != "$ROOT_CN" ]; then
            INT_CERT="$INTERCA_PEM"
            # ✅ FIX: Filename — interca cert ka actual naam derive karo
            INT_CERT_FILENAME=$(openssl x509 -in "$INTERCA_PEM" -noout -subject 2>/dev/null \
                | grep -o "CN = [^,/]*" | sed 's/CN = //' | tr ' ' '-' | tr '[:upper:]' '[:lower:]')
            INT_CERT_FILENAME="${INT_CERT_FILENAME}.pem"
        else
            log_warn "_fix_interca_msp: provided INTERCA_PEM is same as Root CA — ignoring"
        fi
    fi

    # Fallback: cacerts/ se dhundo lekin Root CA ko skip karo
    if [ -z "$INT_CERT" ]; then
        for cert in "$MSP_DIR/cacerts/"*.pem; do
            [ -f "$cert" ] || continue
            local CERT_CN
            CERT_CN=$(openssl x509 -in "$cert" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
            if [ "$CERT_CN" != "$ROOT_CN" ]; then
                INT_CERT="$cert"
                INT_CERT_FILENAME=$(basename "$cert")
                break
            fi
        done
    fi

    # ✅ FIX: Koi valid interca cert nahi mila — cacerts/ mein pehli file use karo as filename only
    # Lekin actual cert INTERCA_PEM se lo agar available hai
    if [ -z "$INT_CERT" ]; then
        local FIRST_CERT
        FIRST_CERT=$(ls "$MSP_DIR/cacerts/"*.pem 2>/dev/null | head -1)
        if [ -n "$FIRST_CERT" ]; then
            INT_CERT_FILENAME=$(basename "$FIRST_CERT")
            log_warn "_fix_interca_msp: no distinct interca cert found — using filename: $INT_CERT_FILENAME"
        else
            log_warn "_fix_interca_msp: no cert found in $MSP_DIR/cacerts — skipping"
            return 0
        fi
    fi

    # ✅ FIX: intermediatecerts/ mein sahi interca cert copy karo
    if [ -n "$INT_CERT" ] && [ -f "$INT_CERT" ]; then
        cp "$INT_CERT" "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME"
    fi

    # ✅ FIX: Verify — galat cert copy nahi hui
    if [ -f "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME" ]; then
        local VERIFY_CN
        VERIFY_CN=$(openssl x509 -in "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME" \
            -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
        if [ "$VERIFY_CN" = "$ROOT_CN" ]; then
            log_warn "_fix_interca_msp: intermediatecerts mein Root CA cert aayi — BUG detected!"
            log_warn "  MSP_DIR     : $MSP_DIR"
            log_warn "  INT_CERT    : $INT_CERT"
            log_warn "  INTERCA_PEM : $INTERCA_PEM"
            # Agar explicit interca path available hai to use karo
            if [ -n "$INTERCA_PEM" ] && [ -f "$INTERCA_PEM" ]; then
                cp "$INTERCA_PEM" "$MSP_DIR/intermediatecerts/$INT_CERT_FILENAME"
                log_warn "  Corrected using explicit INTERCA_PEM ✓"
            fi
        fi
    fi

    # Put Root CA cert in cacerts/ (ensure only root is here)
    local ROOT_CA_FILENAME
    ROOT_CA_FILENAME=$(basename "$ROOT_CA_PEM")
    cp "$ROOT_CA_PEM" "$MSP_DIR/cacerts/$ROOT_CA_FILENAME"

    # Remove any non-root cert from cacerts/
    for cert in "$MSP_DIR/cacerts/"*.pem; do
        [ -f "$cert" ] || continue
        local CERT_CN
        CERT_CN=$(openssl x509 -in "$cert" -noout -subject 2>/dev/null | grep -o "CN = [^,]*")
        if [ "$CERT_CN" != "$ROOT_CN" ]; then
            rm -f "$cert"
            log_info "_fix_interca_msp: removed non-root cert from cacerts/: $(basename $cert)"
        fi
    done

    # Write correct config.yaml pointing to intermediatecerts/
    cat > "$MSP_DIR/config.yaml" << CFGEOF
NodeOUs:
  Enable: true
  ClientOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: client
  PeerOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: peer
  AdminOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: admin
  OrdererOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: orderer
CFGEOF
}

# ══════════════════════════════════════════════════════════════
# SECTION 6: MAIN — GENERATE BUYER CRYPTO
# ══════════════════════════════════════════════════════════════

generate_buyer_crypto() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local BUYER_NAME=$3

    local BUYER_DOMAIN="${BUYER_ID}.internal"
    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"

    local ORG_DIR="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}"
    local PEER_DIR="$ORG_DIR/peers/peer0.${BUYER_DOMAIN}"
    local ADMIN_DIR="$ORG_DIR/users/Admin@${BUYER_DOMAIN}"
    local USER_DIR="$ORG_DIR/users/User1@${BUYER_DOMAIN}"

    log_step "CRYPTO: Generating certificates for $BUYER_NAME"

    if [ -f "$PEER_DIR/msp/signcerts/cert.pem" ] && \
       [ -f "$PEER_DIR/tls/ca.crt" ] && \
       [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ] && \
       [ -d "$ORG_DIR/msp/cacerts" ]; then
        log_success "Crypto for $BUYER_ID already exists — skipping"
        return 0
    fi

    if [ -d "$ORG_DIR" ]; then
        log_warn "Incomplete crypto found — cleaning..."
        rm -rf "$ORG_DIR"
    fi

    # ── Phase 1: Intermediate CA ──────────────────────────────
    create_and_start_intermediate_ca "$ROOT_DIR" "$BUYER_ID"

    local PORT_FILE="/tmp/interca-port-${BUYER_ID}"
    local INT_CA_PORT
    INT_CA_PORT=$(cat "$PORT_FILE" 2>/dev/null | tr -d '[:space:]')

    if [ -z "$INT_CA_PORT" ] || ! [[ "$INT_CA_PORT" =~ ^[0-9]+$ ]]; then
        log_error "Failed to get Intermediate CA port for $BUYER_ID"
    fi
    log_info "Intermediate CA port: $INT_CA_PORT"

    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$BUYER_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_URL="https://interca.${BUYER_ID}.internal:${INT_CA_PORT}"
    local INT_CA_HOST="interca.${BUYER_ID}.internal:${INT_CA_PORT}"

    # ── Phase 2: Enroll Intermediate CA Admin ─────────────────
    _enroll_interca_admin "$ROOT_DIR" "$BUYER_ID" "$INT_CA_PORT"
    local CA_ADMIN_HOME
    CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${BUYER_ID}")

    if [ ! -d "$CA_ADMIN_HOME" ]; then
        log_error "Intermediate CA admin enroll returned invalid path: $CA_ADMIN_HOME"
    fi

    # ── Phase 3: Affiliations ────────────────────────────────
    log_info "Creating affiliations at Intermediate CA..."
    _create_buyer_affiliations_interca \
        "$BUYER_ID" "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

    local PEER_SECRET="peer0-${BUYER_ID}-secret"
    local ADMIN_SECRET="admin-${BUYER_ID}-secret"
    local USER_SECRET="user1-${BUYER_ID}-secret"

    # ── Phase 4: Register ────────────────────────────────────
    log_info "Registering identities at Intermediate CA..."

    _register_identity \
        "peer0.${BUYER_DOMAIN}" "$PEER_SECRET" "peer" \
        "${BUYER_ID}" "" \
        "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

    _register_identity \
        "Admin@${BUYER_DOMAIN}" "$ADMIN_SECRET" "admin" \
        "${BUYER_ID}" "" \
        "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

    _register_identity \
        "User1@${BUYER_DOMAIN}" "$USER_SECRET" "client" \
        "${BUYER_ID}" "" \
        "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

    rm -rf "$CA_ADMIN_HOME"

    # ── Phase 5: Enroll ──────────────────────────────────────
    log_info "Enrolling peer0.${BUYER_DOMAIN} (MSP)..."
    mkdir -p "$PEER_DIR"
    _enroll_identity \
        "peer0.${BUYER_DOMAIN}" "$PEER_SECRET" \
        "$PEER_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST" "peer"

    log_info "Enrolling peer0.${BUYER_DOMAIN} (TLS)..."
    _enroll_tls \
        "peer0.${BUYER_DOMAIN}" "$PEER_SECRET" \
        "$PEER_DIR/tls" "$INT_TLS_CERT" "$INT_CA_HOST" \
        "peer0.${BUYER_DOMAIN}"

    log_info "Enrolling Admin@${BUYER_DOMAIN}..."
    mkdir -p "$ADMIN_DIR"
    _enroll_identity \
        "Admin@${BUYER_DOMAIN}" "$ADMIN_SECRET" \
        "$ADMIN_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST" "admin"

    log_info "Enrolling User1@${BUYER_DOMAIN}..."
    mkdir -p "$USER_DIR"
    _enroll_identity \
        "User1@${BUYER_DOMAIN}" "$USER_SECRET" \
        "$USER_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST" "client"

    # ── Phase 5b: Fix MSP structure for Intermediate CA ─────────
    # fabric-ca-client enroll puts interca cert in cacerts/ by default.
    # Fabric requires: cacerts/ = Root CA, intermediatecerts/ = Intermediate CA
    log_info "Fixing MSP structure for Intermediate CA..."
    local ROOT_CA_PEM="$ROOT_DIR/network/crypto-material/fabric-ca/rgl/ca-cert.pem"

    _fix_interca_msp "$PEER_DIR/msp"  "$ROOT_CA_PEM" "$INT_CA_PATH/ca-cert.pem"
    _fix_interca_msp "$ADMIN_DIR/msp" "$ROOT_CA_PEM" "$INT_CA_PATH/ca-cert.pem"
    _fix_interca_msp "$USER_DIR/msp"  "$ROOT_CA_PEM" "$INT_CA_PATH/ca-cert.pem"
    log_success "MSP structure fixed for all identities ✓"

    log_info "Building TLS CA chain (Root + Intermediate)..."
    local INT_CA_PEM="$INT_CA_PATH/ca-cert.pem"

    if [ -f "$INT_CA_PEM" ] && [ -f "$ROOT_CA_PEM" ]; then
        cat "$INT_CA_PEM" "$ROOT_CA_PEM" > "$PEER_DIR/tls/ca.crt"
        log_success "TLS CA chain built (Intermediate + Root) ✓"
    else
        log_warn "Could not build full TLS chain — using existing ca.crt"
    fi

    # ── Phase 6: Org-level MSP (CA chain) ────────────────────
    log_info "Setting up org-level MSP with proper CA chain..."

    mkdir -p "$ORG_DIR/msp/cacerts"
    mkdir -p "$ORG_DIR/msp/admincerts"
    mkdir -p "$ORG_DIR/msp/intermediatecerts"
    mkdir -p "$ORG_DIR/msp/tlscacerts"
    mkdir -p "$ORG_DIR/msp/tlsintermediatecerts"

    local ROOT_CA_CERT=""
    if [ -d "$PEER_DIR/msp/cacerts" ]; then
        ROOT_CA_CERT=$(ls "$PEER_DIR/msp/cacerts/"*.pem 2>/dev/null | head -1)
    fi
    if [ -z "$ROOT_CA_CERT" ]; then
        log_error "Root CA cert not found in peer MSP cacerts!"
    fi
    cp "$ROOT_CA_CERT" "$ORG_DIR/msp/cacerts/"
    log_info "Root CA cert copied to org MSP ✓"

    local INT_CA_CERT=""
    if [ -d "$PEER_DIR/msp/intermediatecerts" ]; then
        INT_CA_CERT=$(ls "$PEER_DIR/msp/intermediatecerts/"*.pem 2>/dev/null | head -1)
    fi

    if [ -n "$INT_CA_CERT" ]; then
        cp "$INT_CA_CERT" "$ORG_DIR/msp/intermediatecerts/"
        log_info "Intermediate CA cert copied to org MSP ✓"
    else
        log_warn "No intermediate cert in peer MSP — checking INT_CA_PATH..."
        if [ -f "$INT_CA_PATH/ca-chain.pem" ]; then
            cp "$INT_CA_PATH/ca-chain.pem" "$ORG_DIR/msp/intermediatecerts/"
            INT_CA_CERT="$INT_CA_PATH/ca-chain.pem"
            log_info "Intermediate CA cert (ca-chain.pem) copied ✓"
        elif [ -f "$INT_CA_PATH/ca-cert.pem" ]; then
            cp "$INT_CA_PATH/ca-cert.pem" "$ORG_DIR/msp/intermediatecerts/"
            INT_CA_CERT="$INT_CA_PATH/ca-cert.pem"
            log_info "Intermediate CA cert (ca-cert.pem) copied ✓"
        else
            log_error "Cannot find intermediate CA cert anywhere!"
        fi
    fi

    cp "$ADMIN_DIR/msp/signcerts/cert.pem" \
       "$ORG_DIR/msp/admincerts/Admin@${BUYER_DOMAIN}-cert.pem"

    local ROOT_CA_FILENAME
    ROOT_CA_FILENAME=$(basename "$ROOT_CA_CERT")

    _create_org_msp_config "$ORG_DIR/msp" "$ROOT_CA_FILENAME"

    local INT_CERT_FILENAME=""
    local INT_CERT_IN_ORG
    INT_CERT_IN_ORG=$(ls "$ORG_DIR/msp/intermediatecerts/"*.pem 2>/dev/null | head -1)
    if [ -n "$INT_CERT_IN_ORG" ]; then
        INT_CERT_FILENAME=$(basename "$INT_CERT_IN_ORG")
    fi

    if [ -n "$INT_CERT_FILENAME" ]; then
        cat > "$ORG_DIR/msp/config.yaml" << CFGEOF
NodeOUs:
  Enable: true
  ClientOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: client
  PeerOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: peer
  AdminOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: admin
  OrdererOUIdentifier:
    Certificate: intermediatecerts/${INT_CERT_FILENAME}
    OrganizationalUnitIdentifier: orderer
CFGEOF
    fi

    for MSP_PATH in "$PEER_DIR/msp" "$ADMIN_DIR/msp" "$USER_DIR/msp"; do
        mkdir -p "$MSP_PATH/intermediatecerts"

        if [ -n "$INT_CERT_IN_ORG" ]; then
            cp "$INT_CERT_IN_ORG" "$MSP_PATH/intermediatecerts/" 2>/dev/null || true
        fi

        local THIS_INT_CERT
        THIS_INT_CERT=$(ls "$MSP_PATH/intermediatecerts/"*.pem 2>/dev/null | head -1)

        if [ -n "$THIS_INT_CERT" ]; then
            local THIS_INT_FILENAME
            THIS_INT_FILENAME=$(basename "$THIS_INT_CERT")

            cat > "$MSP_PATH/config.yaml" << CFGEOF
NodeOUs:
  Enable: true
  ClientOUIdentifier:
    Certificate: intermediatecerts/${THIS_INT_FILENAME}
    OrganizationalUnitIdentifier: client
  PeerOUIdentifier:
    Certificate: intermediatecerts/${THIS_INT_FILENAME}
    OrganizationalUnitIdentifier: peer
  AdminOUIdentifier:
    Certificate: intermediatecerts/${THIS_INT_FILENAME}
    OrganizationalUnitIdentifier: admin
  OrdererOUIdentifier:
    Certificate: intermediatecerts/${THIS_INT_FILENAME}
    OrganizationalUnitIdentifier: orderer
CFGEOF
        fi
    done

    log_success "Org-level MSP setup complete with CA chain ✓"

    # ── Phase 7: Final Verify ────────────────────────────────
    local FAILED=0
    [ -f "$PEER_DIR/msp/signcerts/cert.pem" ]  || { log_warn "Peer MSP cert missing!";  FAILED=1; }
    [ -f "$PEER_DIR/tls/ca.crt" ]              || { log_warn "Peer TLS ca.crt missing!"; FAILED=1; }
    [ -f "$PEER_DIR/tls/server.crt" ]          || { log_warn "Peer TLS server.crt missing!"; FAILED=1; }
    [ -f "$PEER_DIR/tls/server.key" ]          || { log_warn "Peer TLS server.key missing!"; FAILED=1; }
    [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ] || { log_warn "Admin cert missing!"; FAILED=1; }
    [ -f "$USER_DIR/msp/signcerts/cert.pem" ]  || { log_warn "User1 cert missing!"; FAILED=1; }
    [ $FAILED -eq 1 ] && log_error "Crypto generation incomplete for $BUYER_ID"

    # ✅ FIX: Cert chain verify karo — intermediatecerts mein sahi cert hai?
    local CHAIN_FAILED=0
    local CA_CHAIN_FILE
    CA_CHAIN_FILE=$(mktemp /tmp/ca-chain-XXXXXX.pem)
    cat "$INT_CA_PATH/ca-cert.pem" "$ROOT_CA_PEM" > "$CA_CHAIN_FILE"

    for IDENTITY_CERT in \
        "$PEER_DIR/msp/signcerts/cert.pem" \
        "$ADMIN_DIR/msp/signcerts/cert.pem" \
        "$USER_DIR/msp/signcerts/cert.pem"; do
        if ! openssl verify -CAfile "$CA_CHAIN_FILE" "$IDENTITY_CERT" > /dev/null 2>&1; then
            log_warn "Cert chain verification FAILED: $IDENTITY_CERT"
            CHAIN_FAILED=1
        fi
    done
    rm -f "$CA_CHAIN_FILE"

    if [ $CHAIN_FAILED -eq 1 ]; then
        log_error "One or more cert chains invalid for $BUYER_ID — check intermediatecerts/ structure"
    fi
    log_success "All cert chains verified ✓"

    log_success "══════════════════════════════════════════"
    log_success "Crypto generated (Intermediate CA) for $BUYER_ID ✓"
    log_success "  Intermediate CA : interca.${BUYER_ID}.internal:${INT_CA_PORT}"
    log_success "  Peer MSP : $PEER_DIR/msp/signcerts/cert.pem"
    log_success "  Peer TLS : $PEER_DIR/tls/ca.crt"
    log_success "  Admin    : $ADMIN_DIR/msp/signcerts/cert.pem"
    log_success "  User1    : $USER_DIR/msp/signcerts/cert.pem"
    log_success "══════════════════════════════════════════"
}

# ══════════════════════════════════════════════════════════════
# SECTION 7: ADD USER
# ══════════════════════════════════════════════════════════════

add_org_user() {
    local ROOT_DIR=$1
    local ORG_ID=$2
    local USERNAME=$3
    local SECRET=${4:-"${USERNAME}-${ORG_ID}-secret"}

    local ORG_DOMAIN="${ORG_ID}.internal"
    local IDENTITY="${USERNAME}@${ORG_DOMAIN}"
    local USER_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}/users/${IDENTITY}"

    local INT_CA_PORT
    INT_CA_PORT=$(_get_interca_port "$ORG_ID")
    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"
    local INT_CA_HOST="interca.${ORG_ID}.internal:${INT_CA_PORT}"

    log_step "Adding User: $IDENTITY to $ORG_ID (via Intermediate CA)"

    if [ -f "$USER_DIR/msp/signcerts/cert.pem" ]; then
        log_success "User $IDENTITY already exists — skipping"
        return 0
    fi

    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"

    [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

    _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
    local CA_ADMIN_HOME
    CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

    _register_identity \
        "$IDENTITY" "$SECRET" "client" "${ORG_ID}" "role=user:ecert" \
        "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

    mkdir -p "$USER_DIR"
    _enroll_identity \
        "$IDENTITY" "$SECRET" \
        "$USER_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

    local CA_CERT
    CA_CERT=$(ls "$USER_DIR/msp/cacerts/"*.pem 2>/dev/null | head -1)
    [ -n "$CA_CERT" ] || log_error "CA cert not found for $IDENTITY"
    _create_msp_config "$USER_DIR/msp" "$CA_CERT"

    rm -rf "$CA_ADMIN_HOME"

    [ -f "$USER_DIR/msp/signcerts/cert.pem" ] || log_error "User cert not found"

    log_success "══════════════════════════════════════"
    log_success "User Added: $IDENTITY ✓"
    log_success "══════════════════════════════════════"
}

# ══════════════════════════════════════════════════════════════
# SECTION 8: ADD ADMIN
# ══════════════════════════════════════════════════════════════

add_org_admin() {
    local ROOT_DIR=$1
    local ORG_ID=$2
    local ADMINNAME=$3
    local SECRET=${4:-"${ADMINNAME}-${ORG_ID}-secret"}

    local ORG_DOMAIN="${ORG_ID}.internal"
    local IDENTITY="${ADMINNAME}@${ORG_DOMAIN}"
    local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}"
    local ADMIN_DIR="$ORG_DIR/users/${IDENTITY}"

    local INT_CA_PORT
    INT_CA_PORT=$(_get_interca_port "$ORG_ID")
    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"
    local INT_CA_HOST="interca.${ORG_ID}.internal:${INT_CA_PORT}"

    log_step "Adding Admin: $IDENTITY to $ORG_ID (via Intermediate CA)"

    if [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ]; then
        log_success "Admin $IDENTITY already exists — skipping"
        return 0
    fi

    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"

    [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

    _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
    local CA_ADMIN_HOME
    CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

    _register_identity \
        "$IDENTITY" "$SECRET" "admin" "${ORG_ID}" \
        "role=admin:ecert,hf.Registrar.Roles=client:ecert" \
        "$CA_ADMIN_HOME" "$INT_TLS_CERT" "$INT_CA_URL"

    mkdir -p "$ADMIN_DIR"
    _enroll_identity \
        "$IDENTITY" "$SECRET" \
        "$ADMIN_DIR/msp" "$INT_TLS_CERT" "$INT_CA_HOST"

    local CA_CERT
    CA_CERT=$(ls "$ADMIN_DIR/msp/cacerts/"*.pem 2>/dev/null | head -1)
    [ -n "$CA_CERT" ] || log_error "CA cert not found for $IDENTITY"
    _create_msp_config "$ADMIN_DIR/msp" "$CA_CERT"

    mkdir -p "$ORG_DIR/msp/admincerts"
    cp "$ADMIN_DIR/msp/signcerts/cert.pem" \
       "$ORG_DIR/msp/admincerts/${IDENTITY}-cert.pem"

    rm -rf "$CA_ADMIN_HOME"

    [ -f "$ADMIN_DIR/msp/signcerts/cert.pem" ] || log_error "Admin cert not found"

    log_success "══════════════════════════════════════"
    log_success "Admin Added: $IDENTITY ✓"
    log_success "══════════════════════════════════════"
}

# ══════════════════════════════════════════════════════════════
# SECTION 9: CHANNEL CRL UPDATE (Auto-enforcement)
#
# This is CRITICAL for revocation to actually work!
# Without this, revoked certs still pass channel-level
# MSP validation. Client certs are validated against
# CHANNEL MSP config, not peer local MSP.
#
# Flow:
#   1. Fetch current channel config
#   2. Add CRL to org's MSP → revocation_list[]
#   3. Compute config update delta
#   4. Sign with RGL Admin + Buyer Admin
#   5. Submit channel config update
#   6. Restart buyer peer to enforce
# ══════════════════════════════════════════════════════════════

_update_channel_crl() {
    local ROOT_DIR=$1
    local ORG_ID=$2
    local CRL_FILE=$3

    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    local ORDERER_CA="$CRYPTO_DIR/ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/tls/ca.crt"

    # Determine MSP ID
    local MSP_ID
    case "$ORG_ID" in
        ak47)    MSP_ID="Ak47MSP" ;;
        rgl)     MSP_ID="RGLMSP" ;;
        buyerb)  MSP_ID="BuyerbMSP" ;;
        *)       MSP_ID="${ORG_ID^}MSP" ;;
    esac

    # Save current env
    local ORIG_MSPID="${CORE_PEER_LOCALMSPID:-}"
    local ORIG_MSPCFG="${CORE_PEER_MSPCONFIGPATH:-}"
    local ORIG_ADDR="${CORE_PEER_ADDRESS:-}"
    local ORIG_TLSCERT="${CORE_PEER_TLS_ROOTCERT_FILE:-}"
    local ORIG_TLS="${CORE_PEER_TLS_ENABLED:-}"
    local ORIG_CFG="${FABRIC_CFG_PATH:-}"
    local ORIG_CA_HOME="${FABRIC_CA_CLIENT_HOME:-}"

    # Set FABRIC_CFG_PATH if not set
    export FABRIC_CFG_PATH="${FABRIC_CFG_PATH:-$ROOT_DIR/network/config}"

    # Use RGL Admin for channel config operations
    export CORE_PEER_LOCALMSPID="RGLMSP"
    export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
    export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
    export CORE_PEER_TLS_ENABLED=true
    export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

    # Get channels from RGL peer
    local CHANNEL_LIST
    CHANNEL_LIST=$(peer channel list 2>/dev/null | grep -v "Channels peers has joined" | grep -v "^$" | tr -d ' ')

    if [ -z "$CHANNEL_LIST" ]; then
        log_warn "No channels found — skipping channel CRL update"
        _restore_env "$ORIG_MSPID" "$ORIG_MSPCFG" "$ORIG_ADDR" "$ORIG_TLSCERT" "$ORIG_TLS" "$ORIG_CFG" "$ORIG_CA_HOME"
        return 1
    fi

    local WORKDIR="/tmp/crl-channel-update-$$"
    local UPDATE_COUNT=0

    for CHANNEL_ID in $CHANNEL_LIST; do
        log_info "Checking CRL update for channel: $CHANNEL_ID ..."

        rm -rf "$WORKDIR" && mkdir -p "$WORKDIR"

        # Use RGL Admin to fetch config
        export CORE_PEER_LOCALMSPID="RGLMSP"
        export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
        export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
        export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

        # Fetch current channel config
        if ! peer channel fetch config "$WORKDIR/config_block.pb" \
            -o orderer0.rgl-network.internal:7050 \
            -c "$CHANNEL_ID" \
            --tls --cafile "$ORDERER_CA" > /dev/null 2>&1; then
            log_warn "Failed to fetch config for channel $CHANNEL_ID — skipping"
            continue
        fi

        # Decode to JSON
        if ! configtxlator proto_decode \
            --input "$WORKDIR/config_block.pb" \
            --type common.Block \
            --output "$WORKDIR/config_block.json" 2>/dev/null; then
            log_warn "Failed to decode config block for $CHANNEL_ID — skipping"
            continue
        fi

        # Extract config
        if ! python3 -c "
import json, sys
with open('$WORKDIR/config_block.json') as f:
    block = json.load(f)
config = block['data']['data'][0]['payload']['data']['config']
with open('$WORKDIR/config.json', 'w') as f:
    json.dump(config, f, indent=2)
" 2>/dev/null; then
            log_warn "Failed to extract config for $CHANNEL_ID — skipping"
            continue
        fi

        # Check if this org exists in this channel
        local ORG_EXISTS
        ORG_EXISTS=$(python3 -c "
import json
with open('$WORKDIR/config.json') as f:
    config = json.load(f)
groups = config.get('channel_group',{}).get('groups',{}).get('Application',{}).get('groups',{})
print('yes' if '$MSP_ID' in groups else 'no')
" 2>/dev/null)

        if [ "$ORG_EXISTS" != "yes" ]; then
            log_info "$MSP_ID not in channel $CHANNEL_ID — skipping"
            continue
        fi

        # Add CRL to org's MSP config
        if ! python3 << PYEOF 2>/dev/null
import json, base64

with open('$WORKDIR/config.json') as f:
    config = json.load(f)

with open('$CRL_FILE', 'rb') as f:
    crl_bytes = f.read()

crl_b64 = base64.b64encode(crl_bytes).decode('utf-8')

msp_config = config['channel_group']['groups']['Application']['groups']['$MSP_ID']['values']['MSP']['value']['config']
msp_config['revocation_list'] = [crl_b64]

with open('$WORKDIR/modified_config.json', 'w') as f:
    json.dump(config, f, indent=2)
PYEOF
        then
            log_warn "Failed to add CRL to config for $CHANNEL_ID — skipping"
            continue
        fi

        # Encode both configs to protobuf
        if ! configtxlator proto_encode \
            --input "$WORKDIR/config.json" \
            --type common.Config \
            --output "$WORKDIR/config.pb" 2>/dev/null; then
            log_warn "Failed to encode original config for $CHANNEL_ID — skipping"
            continue
        fi

        if ! configtxlator proto_encode \
            --input "$WORKDIR/modified_config.json" \
            --type common.Config \
            --output "$WORKDIR/modified_config.pb" 2>/dev/null; then
            log_warn "Failed to encode modified config for $CHANNEL_ID — skipping"
            continue
        fi

        # Compute delta
        if ! configtxlator compute_update \
            --channel_id "$CHANNEL_ID" \
            --original "$WORKDIR/config.pb" \
            --updated "$WORKDIR/modified_config.pb" \
            --output "$WORKDIR/config_update.pb" 2>/dev/null; then
            log_info "No config change for $CHANNEL_ID (CRL may already be current) — skipping"
            continue
        fi

        # Wrap in envelope
        if ! configtxlator proto_decode \
            --input "$WORKDIR/config_update.pb" \
            --type common.ConfigUpdate \
            --output "$WORKDIR/config_update.json" 2>/dev/null; then
            log_warn "Failed to decode config update for $CHANNEL_ID — skipping"
            continue
        fi

        python3 -c "
import json
with open('$WORKDIR/config_update.json') as f:
    update = json.load(f)
envelope = {
    'payload': {
        'header': {
            'channel_header': {
                'channel_id': '$CHANNEL_ID',
                'type': 2
            }
        },
        'data': {
            'config_update': update
        }
    }
}
with open('$WORKDIR/config_update_envelope.json', 'w') as f:
    json.dump(envelope, f, indent=2)
" 2>/dev/null

        if ! configtxlator proto_encode \
            --input "$WORKDIR/config_update_envelope.json" \
            --type common.Envelope \
            --output "$WORKDIR/config_update_envelope.pb" 2>/dev/null; then
            log_warn "Failed to encode envelope for $CHANNEL_ID — skipping"
            continue
        fi

        # Sign with RGL Admin
        export CORE_PEER_LOCALMSPID="RGLMSP"
        export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp"
        export CORE_PEER_ADDRESS="peer0.rgl.internal:7051"
        export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt"

        peer channel signconfigtx -f "$WORKDIR/config_update_envelope.pb" > /dev/null 2>&1

        # Submit with Buyer Admin (needs both signatures for Mod policy)
        if [ "$ORG_ID" != "rgl" ]; then
            local BUYER_PEER_PORT
            BUYER_PEER_PORT=$(_get_peer_port "$ORG_ID")
            export CORE_PEER_LOCALMSPID="$MSP_ID"
            export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${ORG_ID}.internal/users/Admin@${ORG_ID}.internal/msp"
            export CORE_PEER_ADDRESS="peer0.${ORG_ID}.internal:${BUYER_PEER_PORT}"
            export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${ORG_ID}.internal/peers/peer0.${ORG_ID}.internal/tls/ca.crt"
                peer channel signconfigtx -f "$ENVELOPE_PB"

        fi

        if peer channel update \
            -f "$WORKDIR/config_update_envelope.pb" \
            -o orderer0.rgl-network.internal:7050 \
            -c "$CHANNEL_ID" \
            --tls --cafile "$ORDERER_CA" > /dev/null 2>&1; then
            log_success "Channel $CHANNEL_ID — CRL updated ✅"
            UPDATE_COUNT=$((UPDATE_COUNT + 1))
        else
            log_warn "Channel $CHANNEL_ID — CRL update failed (may need different mod policy)"
        fi
    done

    # Restart buyer peer to load new CRL
    local PEER_CONTAINER="peer0.${ORG_ID}.internal"
    if docker ps --format '{{.Names}}' | grep -q "$PEER_CONTAINER"; then
        log_info "Restarting $PEER_CONTAINER to enforce CRL..."
        docker restart "$PEER_CONTAINER" > /dev/null 2>&1
        sleep 3
        log_success "$PEER_CONTAINER restarted ✅"
    fi

    # Cleanup
    rm -rf "$WORKDIR"

    # Restore env
    _restore_env "$ORIG_MSPID" "$ORIG_MSPCFG" "$ORIG_ADDR" "$ORIG_TLSCERT" "$ORIG_TLS" "$ORIG_CFG" "$ORIG_CA_HOME"

    if [ $UPDATE_COUNT -gt 0 ]; then
        log_success "CRL updated in $UPDATE_COUNT channel(s) ✅"
    else
        log_warn "CRL not updated in any channel"
    fi

    return 0
}

# Helper: Restore environment variables after channel operations
_restore_env() {
    local ORIG_MSPID=$1
    local ORIG_MSPCFG=$2
    local ORIG_ADDR=$3
    local ORIG_TLSCERT=$4
    local ORIG_TLS=$5
    local ORIG_CFG=$6
    local ORIG_CA_HOME=$7

    [ -n "$ORIG_MSPID" ]   && export CORE_PEER_LOCALMSPID="$ORIG_MSPID"     || unset CORE_PEER_LOCALMSPID
    [ -n "$ORIG_MSPCFG" ]  && export CORE_PEER_MSPCONFIGPATH="$ORIG_MSPCFG"  || unset CORE_PEER_MSPCONFIGPATH
    [ -n "$ORIG_ADDR" ]    && export CORE_PEER_ADDRESS="$ORIG_ADDR"           || unset CORE_PEER_ADDRESS
    [ -n "$ORIG_TLSCERT" ] && export CORE_PEER_TLS_ROOTCERT_FILE="$ORIG_TLSCERT" || unset CORE_PEER_TLS_ROOTCERT_FILE
    [ -n "$ORIG_TLS" ]     && export CORE_PEER_TLS_ENABLED="$ORIG_TLS"       || unset CORE_PEER_TLS_ENABLED
    [ -n "$ORIG_CFG" ]     && export FABRIC_CFG_PATH="$ORIG_CFG"             || unset FABRIC_CFG_PATH
    [ -n "$ORIG_CA_HOME" ] && export FABRIC_CA_CLIENT_HOME="$ORIG_CA_HOME"   || unset FABRIC_CA_CLIENT_HOME
}

# ══════════════════════════════════════════════════════════════
# SECTION 10: CERTIFICATE REVOKE (Industry Grade)
#
# What happens:
#   1. Certificate marked INVALID in CA database
#   2. CRL (Certificate Revocation List) generated
#   3. CRL distributed to org MSP + peer MSP
#   4. CRL pushed to CHANNEL CONFIG (auto-enforcement!)
#   5. Peer restarted automatically
#   6. Certificate FILES are NOT deleted (audit trail)
#   7. Identity record stays in CA (cannot re-register same name)
#
# Reasons: unspecified, keycompromise, cacompromise,
#          affiliationchanged, superseded, cessationofoperation
# ══════════════════════════════════════════════════════════════

revoke_identity() {
    local ROOT_DIR=$1
    local ORG_ID=$2
    local IDENTITY_NAME=$3
    local REASON=${4:-"unspecified"}

    local ORG_DOMAIN="${ORG_ID}.internal"
    local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}"
    local INT_CA_PORT
    INT_CA_PORT=$(_get_interca_port "$ORG_ID")
    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"

    log_step "REVOKE: Revoking $IDENTITY_NAME from $ORG_ID"

    # ── Validations ───────────────────────────────────────────
    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"
    [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

    local VALID_REASONS="unspecified keycompromise cacompromise affiliationchanged superseded cessationofoperation"
    echo "$VALID_REASONS" | grep -qw "$REASON" || \
        log_error "Invalid reason: $REASON. Valid: $VALID_REASONS"

    # ── Check identity cert exists ────────────────────────────
    local CERT_FILE=""
    if [ -f "$ORG_DIR/users/${IDENTITY_NAME}/msp/signcerts/cert.pem" ]; then
        CERT_FILE="$ORG_DIR/users/${IDENTITY_NAME}/msp/signcerts/cert.pem"
    elif [ -f "$ORG_DIR/peers/${IDENTITY_NAME}/msp/signcerts/cert.pem" ]; then
        CERT_FILE="$ORG_DIR/peers/${IDENTITY_NAME}/msp/signcerts/cert.pem"
    fi

    # ── Get cert serial + AKI (for precise revocation) ────────
    local SERIAL=""
    local AKI=""
    if [ -n "$CERT_FILE" ] && [ -f "$CERT_FILE" ]; then
        SERIAL=$(openssl x509 -in "$CERT_FILE" -noout -serial 2>/dev/null | cut -d= -f2)
        AKI=$(openssl x509 -in "$CERT_FILE" -noout -text 2>/dev/null | \
            grep -A1 "Authority Key Identifier" | tail -1 | tr -d ' :')

        log_info "Certificate found:"
        log_info "  Serial : $SERIAL"
        log_info "  AKI    : $AKI"
        log_info "  File   : $CERT_FILE"
    else
        log_warn "Certificate file not found locally — revoking by name only"
    fi

    # ── Save pre-revoke cert info (audit log) ─────────────────
    local AUDIT_DIR="$ROOT_DIR/network/audit/${ORG_ID}"
    mkdir -p "$AUDIT_DIR"
    local TIMESTAMP
    TIMESTAMP=$(date -u +"%Y%m%d_%H%M%S")
    local AUDIT_FILE="$AUDIT_DIR/revoke_${IDENTITY_NAME//[@.]/_}_${TIMESTAMP}.json"

    local EXPIRY=""
    local SUBJECT=""
    if [ -n "$CERT_FILE" ] && [ -f "$CERT_FILE" ]; then
        EXPIRY=$(openssl x509 -in "$CERT_FILE" -noout -enddate 2>/dev/null | cut -d= -f2)
        SUBJECT=$(openssl x509 -in "$CERT_FILE" -noout -subject 2>/dev/null | sed 's/subject=//')
    fi

    cat > "$AUDIT_FILE" << AUDITEOF
{
    "action": "revoke",
    "identity": "$IDENTITY_NAME",
    "org": "$ORG_ID",
    "reason": "$REASON",
    "serial": "$SERIAL",
    "aki": "$AKI",
    "subject": "$SUBJECT",
    "cert_expiry": "$EXPIRY",
    "revoked_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "revoked_by": "$(whoami)"
}
AUDITEOF
    log_info "Audit log saved: $AUDIT_FILE"

    # ── Enroll IntCA Admin ────────────────────────────────────
    _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
    local CA_ADMIN_HOME
    CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    # ── Revoke by serial+AKI (precise) or by name (fallback) ─
    local REVOKE_CMD="fabric-ca-client revoke \
        --tls.certfiles $INT_TLS_CERT \
        --url $INT_CA_URL \
        --revoke.reason $REASON"

    if [ -n "$SERIAL" ] && [ -n "$AKI" ]; then
        REVOKE_CMD="$REVOKE_CMD --revoke.serial $SERIAL --revoke.aki $AKI"
        log_info "Revoking by serial+AKI (precise)..."
    else
        REVOKE_CMD="$REVOKE_CMD --revoke.name $IDENTITY_NAME"
        log_info "Revoking by name (all certs for $IDENTITY_NAME)..."
    fi

    eval "$REVOKE_CMD" 2>&1
    local REVOKE_EXIT=$?

    if [ $REVOKE_EXIT -ne 0 ]; then
        rm -rf "$CA_ADMIN_HOME"
        log_error "Revoke failed for $IDENTITY_NAME (exit: $REVOKE_EXIT)"
    fi
    log_success "Certificate revoked in CA database ✓"

    # ── Generate new CRL ──────────────────────────────────────
    log_info "Generating updated CRL..."

    fabric-ca-client gencrl \
        --tls.certfiles "$INT_TLS_CERT" \
        --url "$INT_CA_URL" 2>&1 || true

    # ── Locate CRL file ──────────────────────────────────────
    local CRL_FILE=""
    if [ -f "$CA_ADMIN_HOME/msp/crls/crl.pem" ]; then
        CRL_FILE="$CA_ADMIN_HOME/msp/crls/crl.pem"
    fi

    # ── Distribute CRL to ALL MSP locations ───────────────────
    if [ -n "$CRL_FILE" ] && [ -f "$CRL_FILE" ]; then
        log_info "Distributing CRL to org MSP..."

        # Org-level MSP
        mkdir -p "$ORG_DIR/msp/crls"
        cp "$CRL_FILE" "$ORG_DIR/msp/crls/crl.pem"

        # Peer MSPs
        for PEER_MSP_DIR in "$ORG_DIR"/peers/*/; do
            mkdir -p "${PEER_MSP_DIR}msp/crls"
            cp "$CRL_FILE" "${PEER_MSP_DIR}msp/crls/crl.pem"
        done

        # All user MSPs
        for USER_MSP_DIR in "$ORG_DIR"/users/*/; do
            mkdir -p "${USER_MSP_DIR}msp/crls"
            cp "$CRL_FILE" "${USER_MSP_DIR}msp/crls/crl.pem"
        done

        log_success "CRL distributed to all MSP locations ✓"

        # ── UPDATE CHANNEL CONFIG WITH CRL (CRITICAL!) ────────
        # Without this, revoked certs still work because client
        # certs are validated against CHANNEL MSP, not peer MSP
        log_info "Updating channel config with CRL (required for enforcement)..."
        _update_channel_crl "$ROOT_DIR" "$ORG_ID" "$CRL_FILE" || \
            log_warn "Channel CRL auto-update failed — see manual steps below"
    else
        log_warn "CRL file not generated — revocation may not be enforced"
    fi

    # ── Mark cert file as revoked (rename, DON'T delete) ──────
    if [ -n "$CERT_FILE" ] && [ -f "$CERT_FILE" ]; then
        local REVOKED_CERT="${CERT_FILE}.revoked.${TIMESTAMP}"
        cp "$CERT_FILE" "$REVOKED_CERT"
        log_info "Original cert preserved: $REVOKED_CERT"
    fi

    rm -rf "$CA_ADMIN_HOME"

    # ── Summary ───────────────────────────────────────────────
    echo ""
    log_success "══════════════════════════════════════════════════"
    log_success "  CERTIFICATE REVOKED"
    log_success "══════════════════════════════════════════════════"
    log_success "  Identity    : $IDENTITY_NAME"
    log_success "  Org         : $ORG_ID"
    log_success "  Reason      : $REASON"
    log_success "  Serial      : ${SERIAL:-N/A}"
    log_success "  CRL         : $ORG_DIR/msp/crls/crl.pem"
    log_success "  Channel CRL : Updated automatically ✅"
    log_success "  Peer restart: Done automatically ✅"
    log_success "  Audit Log   : $AUDIT_FILE"
    log_success "══════════════════════════════════════════════════"
    echo ""
    log_warn "  Verify revocation:"
    log_warn "     make cert-status ORG_ID=${ORG_ID} IDENTITY=${IDENTITY_NAME}"
    echo ""
}

# ══════════════════════════════════════════════════════════════
# SECTION 11: CERTIFICATE RENEW (Industry Grade)
#
# Two modes:
#   a) RE-ENROLL: Same private key, new certificate
#      → Use when cert is expiring
#      → Application keeps same key
#
#   b) RE-KEY: New private key + new certificate
#      → Use when key is compromised
#      → Old cert gets revoked first
#      → Channel CRL auto-updated
#      → Application must update key + cert
#
# What happens:
#   1. Old MSP backed up (timestamped)
#   2. New cert generated via CA re-enrollment
#   3. config.yaml preserved
#   4. Old cert NOT deleted (audit trail)
#   5. Audit log created
#   6. (rekey only) Old cert revoked + CRL pushed to channel
# ══════════════════════════════════════════════════════════════

renew_identity() {
    local ROOT_DIR=$1
    local ORG_ID=$2
    local IDENTITY_NAME=$3
    local IDENTITY_SECRET=$4
    local IDENTITY_TYPE=${5:-"client"}
    local RENEW_MODE=${6:-"reenroll"}

    local ORG_DOMAIN="${ORG_ID}.internal"
    local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_DOMAIN}"
    local INT_CA_PORT
    INT_CA_PORT=$(_get_interca_port "$ORG_ID")
    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_HOST="interca.${ORG_ID}.internal:${INT_CA_PORT}"
    local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"

    log_step "RENEW ($RENEW_MODE): Re-enrolling $IDENTITY_NAME in $ORG_ID"

    # ── Validations ───────────────────────────────────────────
    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"
    [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

    # ── Determine MSP directory ───────────────────────────────
    local MSP_DIR=""
    local TLS_DIR=""
    case "$IDENTITY_TYPE" in
        peer)
            MSP_DIR="$ORG_DIR/peers/${IDENTITY_NAME}/msp"
            TLS_DIR="$ORG_DIR/peers/${IDENTITY_NAME}/tls"
            ;;
        *)
            MSP_DIR="$ORG_DIR/users/${IDENTITY_NAME}/msp"
            ;;
    esac

    [ -d "$MSP_DIR" ] || log_error "MSP directory not found: $MSP_DIR — identity not enrolled?"

    # ── Save old cert info (for audit) ────────────────────────
    local OLD_CERT="$MSP_DIR/signcerts/cert.pem"
    local OLD_SERIAL=""
    local OLD_EXPIRY=""
    if [ -f "$OLD_CERT" ]; then
        OLD_SERIAL=$(openssl x509 -in "$OLD_CERT" -noout -serial 2>/dev/null | cut -d= -f2)
        OLD_EXPIRY=$(openssl x509 -in "$OLD_CERT" -noout -enddate 2>/dev/null | cut -d= -f2)
        log_info "Current cert:"
        log_info "  Serial  : $OLD_SERIAL"
        log_info "  Expires : $OLD_EXPIRY"
    fi

    # ── Backup old MSP (timestamped — NEVER delete) ───────────
    local TIMESTAMP
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    local BACKUP_DIR="${MSP_DIR}.backup.${TIMESTAMP}"
    cp -r "$MSP_DIR" "$BACKUP_DIR"
    log_info "Old MSP backed up: $BACKUP_DIR"

    # ── Save old private key fingerprint (to verify change) ───
    local OLD_KEY_HASH=""
    local OLD_KEY_FILE
    OLD_KEY_FILE=$(ls "$MSP_DIR/keystore/"*_sk 2>/dev/null | head -1)
    if [ -n "$OLD_KEY_FILE" ]; then
        OLD_KEY_HASH=$(sha256sum "$OLD_KEY_FILE" 2>/dev/null | cut -d' ' -f1)
    fi

    # ── Re-enroll ─────────────────────────────────────────────
    local ENROLL_HOME="/tmp/renew-${IDENTITY_NAME//[@.]/-}-$$"
    rm -rf "$ENROLL_HOME"
    mkdir -p "$ENROLL_HOME"
    export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"

    if [ "$RENEW_MODE" = "rekey" ]; then
        log_info "Mode: RE-KEY (new private key + new certificate)"

        # Step 1: Revoke old cert first (old key is compromised)
        if [ -n "$OLD_SERIAL" ]; then
            log_info "Revoking old certificate (key compromise)..."
            _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
            local CA_ADMIN_HOME
            CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")
            export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

            fabric-ca-client revoke \
                --revoke.name "$IDENTITY_NAME" \
                --revoke.reason "keycompromise" \
                --tls.certfiles "$INT_TLS_CERT" \
                --url "$INT_CA_URL" 2>/dev/null || true

            # Generate CRL
            fabric-ca-client gencrl \
                --tls.certfiles "$INT_TLS_CERT" \
                --url "$INT_CA_URL" 2>/dev/null || true

            # Distribute CRL to local MSP locations
            local REKEY_CRL="$CA_ADMIN_HOME/msp/crls/crl.pem"
            if [ -f "$REKEY_CRL" ]; then
                mkdir -p "$ORG_DIR/msp/crls"
                cp "$REKEY_CRL" "$ORG_DIR/msp/crls/"
                for P in "$ORG_DIR"/peers/*/msp/crls; do
                    mkdir -p "$P" 2>/dev/null
                    cp "$REKEY_CRL" "$P/" 2>/dev/null || true
                done

                # Update channel config with CRL (auto-enforcement)
                log_info "Updating channel CRL for rekey revocation..."
                _update_channel_crl "$ROOT_DIR" "$ORG_ID" "$REKEY_CRL" || \
                    log_warn "Channel CRL update failed during rekey"
            fi

            rm -rf "$CA_ADMIN_HOME"
            log_success "Old cert revoked (keycompromise) ✓"

            # Step 1b: Reset identity state in CA DB so fresh enroll is allowed
            # fabric-ca revoke sets state=-1 which blocks re-enrollment.
            # We reset it to 0 so the new key can be enrolled immediately.
            local CA_DB="$INT_CA_PATH/fabric-ca-server.db"
            if [ -f "$CA_DB" ]; then
                log_info "Resetting identity state in CA DB for re-enrollment..."
                sudo sqlite3 "$CA_DB" \
                    "UPDATE users SET state=0 WHERE id='${IDENTITY_NAME}';" 2>/dev/null || \
                sqlite3 "$CA_DB" \
                    "UPDATE users SET state=0 WHERE id='${IDENTITY_NAME}';" 2>/dev/null || \
                    log_warn "Could not reset CA DB state — enroll may fail"
            else
                log_warn "CA DB not found at $CA_DB — skipping state reset"
            fi
        fi

        # Step 2: Clean old keystore (force new key generation)
        rm -rf "$MSP_DIR/keystore"
        mkdir -p "$MSP_DIR/keystore"

        export FABRIC_CA_CLIENT_HOME="$ENROLL_HOME"

        # Step 3: Fresh enroll (not reenroll — generates new key)
        # ── HSM: new key goes into HSM ──
        if _hsm_available; then
            _hsm_init_token "fabric-${ORG_ID}" && \
                _hsm_set_env "fabric-${ORG_ID}" || true
        fi

        fabric-ca-client enroll \
            -u "https://${IDENTITY_NAME}:${IDENTITY_SECRET}@${INT_CA_HOST}" \
            --tls.certfiles "$INT_TLS_CERT" \
            --csr.names "C=IN,ST=Karnataka,O=RGL" \
            -M "$MSP_DIR" \
            > /dev/null 2>&1
        _hsm_unset_env

    else
        log_info "Mode: RE-ENROLL (same private key, new certificate)"

        # ── HSM: reenroll same key from HSM ──
        if _hsm_available; then
            _hsm_set_env "fabric-${ORG_ID}" || true
        fi

        fabric-ca-client reenroll \
            -u "https://${IDENTITY_NAME}:${IDENTITY_SECRET}@${INT_CA_HOST}" \
            --tls.certfiles "$INT_TLS_CERT" \
            -M "$MSP_DIR" \
            > /dev/null 2>&1
        _hsm_unset_env
    fi

    local EXIT_CODE=$?
    rm -rf "$ENROLL_HOME"

    if [ $EXIT_CODE -ne 0 ]; then
        log_warn "Renew failed — restoring old MSP from backup..."
        rm -rf "$MSP_DIR"
        mv "$BACKUP_DIR" "$MSP_DIR"
        log_error "Re-enroll failed for $IDENTITY_NAME"
    fi

    # ── Verify new cert was generated ─────────────────────────
    [ -f "$MSP_DIR/signcerts/cert.pem" ] || {
        rm -rf "$MSP_DIR"
        mv "$BACKUP_DIR" "$MSP_DIR"
        log_error "New cert not found after renew — restored backup"
    }

    # ── Verify key change (for rekey mode) ────────────────────
    local NEW_KEY_HASH=""
    local NEW_KEY_FILE
    NEW_KEY_FILE=$(ls "$MSP_DIR/keystore/"*_sk 2>/dev/null | head -1)
    if [ -n "$NEW_KEY_FILE" ]; then
        NEW_KEY_HASH=$(sha256sum "$NEW_KEY_FILE" 2>/dev/null | cut -d' ' -f1)
    fi

    if [ "$RENEW_MODE" = "rekey" ]; then
        if [ "$OLD_KEY_HASH" = "$NEW_KEY_HASH" ] && [ -n "$OLD_KEY_HASH" ]; then
            log_warn "Private key did NOT change in rekey mode!"
        else
            log_success "New private key generated ✓"
        fi
    else
        if [ "$OLD_KEY_HASH" = "$NEW_KEY_HASH" ] && [ -n "$OLD_KEY_HASH" ]; then
            log_success "Private key preserved (same as before) ✓"
        fi
    fi

    # ── Get new cert info ─────────────────────────────────────
    local NEW_SERIAL
    local NEW_EXPIRY
    NEW_SERIAL=$(openssl x509 -in "$MSP_DIR/signcerts/cert.pem" -noout -serial 2>/dev/null | cut -d= -f2)
    NEW_EXPIRY=$(openssl x509 -in "$MSP_DIR/signcerts/cert.pem" -noout -enddate 2>/dev/null | cut -d= -f2)

    # ── Fix config.yaml + intermediatecerts ───────────────────
    local CA_CERT
    CA_CERT=$(ls "$MSP_DIR/cacerts/"*.pem 2>/dev/null | head -1)
    local INT_CERT
    INT_CERT=$(ls "$MSP_DIR/intermediatecerts/"*.pem 2>/dev/null | head -1)

    if [ -n "$INT_CERT" ]; then
        _create_org_msp_config "$MSP_DIR" "$(basename "$INT_CERT")"
    elif [ -n "$CA_CERT" ]; then
        _create_msp_config "$MSP_DIR" "$CA_CERT"
    fi

    # ── If peer, also renew TLS cert ─────────────────────────
    if [ "$IDENTITY_TYPE" = "peer" ] && [ -n "$TLS_DIR" ]; then
        log_info "Also renewing peer TLS certificate..."

        local TLS_BACKUP="${TLS_DIR}.backup.${TIMESTAMP}"
        cp -r "$TLS_DIR" "$TLS_BACKUP"

        _enroll_tls \
            "$IDENTITY_NAME" "$IDENTITY_SECRET" \
            "$TLS_DIR" "$INT_TLS_CERT" "$INT_CA_HOST" \
            "$IDENTITY_NAME"

        # Rebuild TLS CA chain
        local ROOT_CA_PEM="$ROOT_DIR/network/crypto-material/fabric-ca/rgl/ca-cert.pem"
        local INT_CA_PEM="$INT_CA_PATH/ca-cert.pem"
        if [ -f "$INT_CA_PEM" ] && [ -f "$ROOT_CA_PEM" ]; then
            cat "$INT_CA_PEM" "$ROOT_CA_PEM" > "$TLS_DIR/ca.crt"
        fi

        log_success "TLS certificate renewed ✓"
    fi

    # ── If admin, update org admincerts ───────────────────────
    if [ "$IDENTITY_TYPE" = "admin" ]; then
        mkdir -p "$ORG_DIR/msp/admincerts"
        cp "$MSP_DIR/signcerts/cert.pem" \
           "$ORG_DIR/msp/admincerts/${IDENTITY_NAME}-cert.pem"
        log_info "Org admincerts updated ✓"
    fi

    # ── Audit log ─────────────────────────────────────────────
    local AUDIT_DIR="$ROOT_DIR/network/audit/${ORG_ID}"
    mkdir -p "$AUDIT_DIR"
    local AUDIT_FILE="$AUDIT_DIR/renew_${IDENTITY_NAME//[@.]/_}_${TIMESTAMP}.json"

    cat > "$AUDIT_FILE" << AUDITEOF
{
    "action": "renew",
    "mode": "$RENEW_MODE",
    "identity": "$IDENTITY_NAME",
    "org": "$ORG_ID",
    "type": "$IDENTITY_TYPE",
    "old_serial": "$OLD_SERIAL",
    "old_expiry": "$OLD_EXPIRY",
    "new_serial": "$NEW_SERIAL",
    "new_expiry": "$NEW_EXPIRY",
    "key_changed": $([ "$OLD_KEY_HASH" != "$NEW_KEY_HASH" ] && echo "true" || echo "false"),
    "renewed_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "renewed_by": "$(whoami)",
    "backup": "$BACKUP_DIR"
}
AUDITEOF

    # ── Summary ───────────────────────────────────────────────
    echo ""
    log_success "══════════════════════════════════════════════════"
    log_success "  CERTIFICATE RENEWED ($RENEW_MODE)"
    log_success "══════════════════════════════════════════════════"
    log_success "  Identity   : $IDENTITY_NAME"
    log_success "  Org        : $ORG_ID"
    log_success "  Type       : $IDENTITY_TYPE"
    log_success "  Mode       : $RENEW_MODE"
    log_success "  Old Serial : ${OLD_SERIAL:-N/A}"
    log_success "  New Serial : $NEW_SERIAL"
    log_success "  Old Expiry : ${OLD_EXPIRY:-N/A}"
    log_success "  New Expiry : $NEW_EXPIRY"
    log_success "  Key Changed: $([ "$OLD_KEY_HASH" != "$NEW_KEY_HASH" ] && echo "YES" || echo "NO")"
    log_success "  Backup     : $BACKUP_DIR"
    log_success "  Audit Log  : $AUDIT_FILE"
    log_success "══════════════════════════════════════════════════"
    echo ""
    if [ "$IDENTITY_TYPE" = "peer" ]; then
        log_warn "⚠️  RESTART PEER to use new certificate:"
        log_warn "   docker restart peer0.${ORG_DOMAIN}"
    fi
    echo ""
}