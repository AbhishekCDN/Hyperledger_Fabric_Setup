#!/bin/bash
# =====================================================
# RGL Fabric Network — User Certificate Management
#
# Usage:
#   ./manage-user.sh register  --buyer buyer1 --username user1 --role client
#   ./manage-user.sh enroll    --buyer buyer1 --username user1
#   ./manage-user.sh revoke    --buyer buyer1 --username user1 --revoke.reason keycompromise
#   ./manage-user.sh renew     --buyer buyer1 --username user1
#   ./manage-user.sh list      --buyer buyer1
#
# Roles: client, admin, peer
# Revoke reasons: unspecified, keycompromise, cacompromise,
#   affiliationchanged, superseded, cessationofoperation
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
BUYERS_JSON="$ROOT_DIR/network/buyers.json"

export PATH="$ROOT_DIR/bin:$PATH"

# ── Parse Arguments ───────────────────────────────────────────
ACTION="${1:-}"
shift || true

BUYER_ID=""
USERNAME=""
USER_ROLE="client"
USER_SECRET=""
REVOKE_REASON="unspecified"
USER_ATTRS=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --buyer)     BUYER_ID="$2";       shift 2 ;;
        --username)  USERNAME="$2";        shift 2 ;;
        --role)      USER_ROLE="$2";       shift 2 ;;
        --secret)    USER_SECRET="$2";     shift 2 ;;
        --revoke.reason)    REVOKE_REASON="$2";   shift 2 ;;
        --attrs)     USER_ATTRS="$2";      shift 2 ;;
        *) log_error "Unknown arg: $1" ;;
    esac
done

[ -z "$ACTION" ]   && log_error "Action required: register|enroll|revoke|renew|list"
[ -z "$BUYER_ID" ] && log_error "--buyer required (e.g. buyer1)"

# ── Lookup buyer info ─────────────────────────────────────────
BUYER_DOMAIN=$(jq -r --arg id "$BUYER_ID" \
    '.buyers[] | select(.id == $id) | .domain' "$BUYERS_JSON" 2>/dev/null || echo "")
ICA_PORT=$(jq -r --arg id "$BUYER_ID" \
    '.buyers[] | select(.id == $id) | .icaPort' "$BUYERS_JSON" 2>/dev/null || echo "")

[ -z "$BUYER_DOMAIN" ] || [ "$BUYER_DOMAIN" = "null" ] && log_error "Buyer '$BUYER_ID' not found in buyers.json"
[ -z "$ICA_PORT" ] || [ "$ICA_PORT" = "null" ]         && log_error "ICA port not found for '$BUYER_ID'"

ICA_URL="https://admin:adminpw@ica.${BUYER_DOMAIN}:${ICA_PORT}"
ICA_TLS_CERT="$CRYPTO_DIR/icaOrganizations/${BUYER_DOMAIN}/tls-cert.pem"
ICA_ADMIN_HOME="$CRYPTO_DIR/icaOrganizations/${BUYER_DOMAIN}/admin"

# Verify ICA TLS cert exists
[ -f "$ICA_TLS_CERT" ] || log_error "ICA TLS cert not found: $ICA_TLS_CERT. Is ICA running?"

# Set ICA admin as the client home
export FABRIC_CA_CLIENT_HOME="$ICA_ADMIN_HOME"

# =====================================================
# ACTION: REGISTER
# =====================================================
do_register() {
    [ -z "$USERNAME" ] && log_error "--username required"

    # Auto-generate secret if not provided
    if [ -z "$USER_SECRET" ]; then
        USER_SECRET=$(openssl rand -hex 8)
    fi

    log_info "Registering user: ${USERNAME}@${BUYER_DOMAIN} (role: $USER_ROLE)"

    EXTRA_ARGS=""
    if [ -n "$USER_ATTRS" ]; then
        EXTRA_ARGS="--id.attrs $USER_ATTRS"
    fi

    fabric-ca-client register \
        --id.name "${USERNAME}@${BUYER_DOMAIN}" \
        --id.secret "$USER_SECRET" \
        --id.type "$USER_ROLE" \
        $EXTRA_ARGS \
        -u "$ICA_URL" \
        --tls.certfiles "$ICA_TLS_CERT"

    # Save credentials
    local CRED_DIR="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}"
    mkdir -p "$CRED_DIR"
    cat > "$CRED_DIR/credentials.json" <<EOF
{
    "username": "${USERNAME}@${BUYER_DOMAIN}",
    "secret": "$USER_SECRET",
    "role": "$USER_ROLE",
    "buyer": "$BUYER_ID",
    "ica": "ica.${BUYER_DOMAIN}",
    "icaPort": $ICA_PORT,
    "registeredAt": "$(date -Iseconds)",
    "status": "registered"
}
EOF

    log_success "User registered: ${USERNAME}@${BUYER_DOMAIN}"
    echo ""
    echo -e "${GREEN}  Username : ${USERNAME}@${BUYER_DOMAIN}${NC}"
    echo -e "${GREEN}  Secret   : ${USER_SECRET}${NC}"
    echo -e "${GREEN}  Role     : ${USER_ROLE}${NC}"
    echo -e "${YELLOW}  ⚠ Save the secret! Needed for enrollment.${NC}"
    echo ""
    echo "  Next: make enroll-user BUYER_ID=$BUYER_ID USERNAME=$USERNAME"
    echo ""
}

# =====================================================
# ACTION: ENROLL
# =====================================================
do_enroll() {
    [ -z "$USERNAME" ] && log_error "--username required"

    # Try to read saved secret if not provided
    local CRED_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}/credentials.json"
    if [ -z "$USER_SECRET" ] && [ -f "$CRED_FILE" ]; then
        USER_SECRET=$(jq -r '.secret' "$CRED_FILE" 2>/dev/null || echo "")
    fi

    [ -z "$USER_SECRET" ] && log_error "Secret required. Use --secret or register first."

    local USER_MSP_DIR="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}/msp"

    log_info "Enrolling user: ${USERNAME}@${BUYER_DOMAIN}"

    # Remove old MSP if exists (re-enrollment)
    rm -rf "$USER_MSP_DIR"

    fabric-ca-client enroll \
        -u "https://${USERNAME}@${BUYER_DOMAIN}:${USER_SECRET}@ica.${BUYER_DOMAIN}:${ICA_PORT}" \
        -M "$USER_MSP_DIR" \
        --csr.hosts "${USERNAME}@${BUYER_DOMAIN},${BUYER_DOMAIN},localhost" \
        --tls.certfiles "$ICA_TLS_CERT"

    # Copy NodeOU config
    local ORG_MSP="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/msp"
    if [ -f "$ORG_MSP/config.yaml" ]; then
        cp "$ORG_MSP/config.yaml" "$USER_MSP_DIR/config.yaml"
    fi

    # Copy intermediate certs
    if [ -d "$ORG_MSP/intermediatecerts" ]; then
        mkdir -p "$USER_MSP_DIR/intermediatecerts"
        cp "$ORG_MSP/intermediatecerts/"*.pem "$USER_MSP_DIR/intermediatecerts/" 2>/dev/null || true
    fi

    # Update credentials
    if [ -f "$CRED_FILE" ]; then
        local tmp
        tmp=$(mktemp)
        jq '.status = "enrolled" | .enrolledAt = "'"$(date -Iseconds)"'"' "$CRED_FILE" > "$tmp"
        mv "$tmp" "$CRED_FILE"
    fi

    log_success "User enrolled: ${USERNAME}@${BUYER_DOMAIN}"
    log_info "MSP: $USER_MSP_DIR"
}

# =====================================================
# ACTION: REVOKE
# =====================================================
do_revoke() {
    [ -z "$USERNAME" ] && log_error "--username required"

    log_info "Revoking certificate: ${USERNAME}@${BUYER_DOMAIN}"
    log_info "Reason: $REVOKE_REASON"

    fabric-ca-client revoke \
        -e "${USERNAME}@${BUYER_DOMAIN}" \
        -r "$REVOKE_REASON" \
        -u "$ICA_URL" \
        --tls.certfiles "$ICA_TLS_CERT"

    log_success "Certificate revoked: ${USERNAME}@${BUYER_DOMAIN}"

    # Generate updated CRL
    log_info "Generating updated CRL..."
    fabric-ca-client gencrl \
        -u "$ICA_URL" \
        --tls.certfiles "$ICA_TLS_CERT" \
        -M "$ICA_ADMIN_HOME/msp"

    # Copy CRL to org MSP
    local ORG_MSP="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/msp"
    mkdir -p "$ORG_MSP/crls"
    if [ -d "$ICA_ADMIN_HOME/msp/crls" ]; then
        cp "$ICA_ADMIN_HOME/msp/crls/"*.pem "$ORG_MSP/crls/" 2>/dev/null || true
        log_success "CRL updated in org MSP"
    fi

    # Update credentials
    local CRED_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}/credentials.json"
    if [ -f "$CRED_FILE" ]; then
        local tmp
        tmp=$(mktemp)
        jq --arg reason "$REVOKE_REASON" \
            '.status = "revoked" | .revokedAt = "'"$(date -Iseconds)"'" | .revokeReason = $reason' \
            "$CRED_FILE" > "$tmp"
        mv "$tmp" "$CRED_FILE"
    fi

    echo ""
    log_warn "To enforce revocation on the channel, update the channel config with new CRL."
    log_info "Peers will reject transactions from this user after CRL is propagated."
    echo ""
}

# =====================================================
# ACTION: RENEW (Re-enroll)
# =====================================================
do_renew() {
    [ -z "$USERNAME" ] && log_error "--username required"

    local USER_MSP_DIR="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}/msp"

    log_info "Renewing certificate: ${USERNAME}@${BUYER_DOMAIN}"

    # Check if user MSP exists
    if [ ! -d "$USER_MSP_DIR" ]; then
        log_error "User MSP not found at $USER_MSP_DIR. Enroll first."
    fi

    # Re-enroll using existing identity
    export FABRIC_CA_CLIENT_HOME="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}"

    fabric-ca-client reenroll \
        -u "$ICA_URL" \
        -M "$USER_MSP_DIR" \
        --csr.hosts "${USERNAME}@${BUYER_DOMAIN},${BUYER_DOMAIN},localhost" \
        --tls.certfiles "$ICA_TLS_CERT"

    # Reset FABRIC_CA_CLIENT_HOME
    export FABRIC_CA_CLIENT_HOME="$ICA_ADMIN_HOME"

    # Update credentials
    local CRED_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/${USERNAME}@${BUYER_DOMAIN}/credentials.json"
    if [ -f "$CRED_FILE" ]; then
        local tmp
        tmp=$(mktemp)
        jq '.status = "renewed" | .renewedAt = "'"$(date -Iseconds)"'"' "$CRED_FILE" > "$tmp"
        mv "$tmp" "$CRED_FILE"
    fi

    log_success "Certificate renewed: ${USERNAME}@${BUYER_DOMAIN}"
    log_info "MSP: $USER_MSP_DIR"
}

# =====================================================
# ACTION: LIST
# =====================================================
do_list() {
    log_info "Identities registered with ICA for $BUYER_ID:"
    echo ""

    fabric-ca-client identity list \
        -u "$ICA_URL" \
        --tls.certfiles "$ICA_TLS_CERT" 2>&1 || log_warn "Could not query ICA"

    echo ""
    log_info "Local user directories:"

    local USERS_DIR="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users"
    if [ -d "$USERS_DIR" ]; then
        for user_dir in "$USERS_DIR"/*/; do
            [ -d "$user_dir" ] || continue
            local uname
            uname=$(basename "$user_dir")
            local status="unknown"
            local role="unknown"
            if [ -f "$user_dir/credentials.json" ]; then
                status=$(jq -r '.status // "unknown"' "$user_dir/credentials.json" 2>/dev/null)
                role=$(jq -r '.role // "unknown"' "$user_dir/credentials.json" 2>/dev/null)
            fi
            local has_msp="no"
            [ -d "$user_dir/msp/signcerts" ] && has_msp="yes"
            echo -e "  ${CYAN}$uname${NC}  role=$role  status=$status  enrolled=$has_msp"
        done
    else
        log_warn "No users directory found"
    fi
    echo ""
}

# =====================================================
# MAIN
# =====================================================
case "$ACTION" in
    register) do_register ;;
    enroll)   do_enroll   ;;
    revoke)   do_revoke   ;;
    renew)    do_renew    ;;
    list)     do_list     ;;
    *)
        echo ""
        echo "Usage: $0 {register|enroll|revoke|renew|list} --buyer <id> [options]"
        echo ""
        echo "Actions:"
        echo "  register  Register a new user identity with buyer's ICA"
        echo "  enroll    Get certificate for a registered user"
        echo "  revoke    Revoke a user's certificate"
        echo "  renew     Renew (re-enroll) an existing certificate"
        echo "  list      List all users for a buyer"
        echo ""
        echo "Options:"
        echo "  --buyer <id>        Buyer ID (e.g. buyer1)        [REQUIRED]"
        echo "  --username <name>   Username (e.g. user1)          [REQUIRED for register/enroll/revoke/renew]"
        echo "  --role <type>       Role: client|admin|peer        [default: client]"
        echo "  --secret <pw>       Password                       [auto-generated if omitted]"
        echo "  --revoke.reason <reason>   Revoke reason                  [default: unspecified]"
        echo "  --attrs <attrs>     Additional attributes"
        echo ""
        echo "Examples:"
        echo "  $0 register --buyer buyer1 --username user1 --role client"
        echo "  $0 enroll   --buyer buyer1 --username user1"
        echo "  $0 revoke   --buyer buyer1 --username user1 --revoke.reason keycompromise"
        echo "  $0 renew    --buyer buyer1 --username user1"
        echo "  $0 list     --buyer buyer1"
        echo ""
        exit 1
        ;;
esac