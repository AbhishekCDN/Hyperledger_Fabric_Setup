#!/bin/bash
# =====================================================
# RGL Fabric Network — Identity Management
#
# Usage:
#   ./network/scripts/add-identity.sh add-user <ORG_ID> <USERNAME> [SECRET]
#   ./network/scripts/add-identity.sh add-admin <ORG_ID> <ADMINNAME> [SECRET]
#   ./network/scripts/add-identity.sh revoke <ORG_ID> <IDENTITY_NAME> [REASON]
#   ./network/scripts/add-identity.sh renew <ORG_ID> <IDENTITY_NAME> <SECRET> [TYPE]
#   ./network/scripts/add-identity.sh list <ORG_ID>
# =====================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib/utils.sh"
source "$SCRIPT_DIR/lib/crypto.sh"

export PATH="$ROOT_DIR/bin:$PATH"
export FABRIC_CFG_PATH="$ROOT_DIR/network/config"

ACTION=${1:-""}
ORG_ID=${2:-""}

# ─────────────────────────────────────────────────────────────
# ADD USER
# ─────────────────────────────────────────────────────────────
do_add_user() {
    local USERNAME=${3:-""}
    local SECRET=${4:-"${USERNAME}-${ORG_ID}-secret"}

    [ -z "$ORG_ID" ]   && log_error "ORG_ID required"
    [ -z "$USERNAME" ]  && log_error "USERNAME required"

    # Check intermediate CA running
    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running! Buyer not onboarded?"

    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   Adding User: ${USERNAME}@${ORG_ID}.internal${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"

    add_org_user "$ROOT_DIR" "$ORG_ID" "$USERNAME" "$SECRET"

    echo ""
    echo -e "${GREEN}✅ User created successfully!${NC}"
    echo ""
    echo "To use this identity in your application:"
    echo "  Certificate: ./network/crypto-material/peerOrganizations/${ORG_ID}.internal/users/${USERNAME}@${ORG_ID}.internal/msp/signcerts/cert.pem"
    echo "  Private Key: ./network/crypto-material/peerOrganizations/${ORG_ID}.internal/users/${USERNAME}@${ORG_ID}.internal/msp/keystore/"
    echo ""
}

# ─────────────────────────────────────────────────────────────
# ADD ADMIN
# ─────────────────────────────────────────────────────────────
do_add_admin() {
    local ADMINNAME=${3:-""}
    local SECRET=${4:-"${ADMINNAME}-${ORG_ID}-secret"}

    [ -z "$ORG_ID" ]    && log_error "ORG_ID required"
    [ -z "$ADMINNAME" ]  && log_error "ADMINNAME required"

    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"

    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   Adding Admin: ${ADMINNAME}@${ORG_ID}.internal${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"

    add_org_admin "$ROOT_DIR" "$ORG_ID" "$ADMINNAME" "$SECRET"

    echo ""
    echo -e "${GREEN}✅ Admin created successfully!${NC}"
    echo ""
}

# ─────────────────────────────────────────────────────────────
# REVOKE IDENTITY
# ─────────────────────────────────────────────────────────────
do_revoke() {
    local IDENTITY=${3:-""}
    local REASON=${4:-"unspecified"}

    [ -z "$ORG_ID" ]    && log_error "ORG_ID required"
    [ -z "$IDENTITY" ]  && log_error "IDENTITY required (e.g. User1@buyer1.internal)"

    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"

    echo ""
    echo -e "${RED}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${RED}║   ⚠️  REVOKING: ${IDENTITY}${NC}"
    echo -e "${RED}╚══════════════════════════════════════════════╝${NC}"

    echo -e "${YELLOW}Are you sure? This CANNOT be undone! (y/N):${NC}"
    read -r CONFIRM
    [[ "$CONFIRM" != "y" && "$CONFIRM" != "Y" ]] && {
        echo "Cancelled."
        exit 0
    }

    revoke_identity "$ROOT_DIR" "$ORG_ID" "$IDENTITY" "$REASON"

    echo ""
    echo -e "${GREEN}✅ Identity revoked!${NC}"
    echo -e "${YELLOW}⚠️  IMPORTANT: Restart buyer peer to enforce CRL:${NC}"
    echo "   docker restart peer0.${ORG_ID}.internal"
    echo ""
}

# ─────────────────────────────────────────────────────────────
# RENEW IDENTITY
# ─────────────────────────────────────────────────────────────
do_renew() {
    local IDENTITY=${3:-""}
    local SECRET=${4:-""}
    local TYPE=${5:-"client"}
    local MODE=${6:-"reenroll"}    # reenroll or rekey

    [ -z "$ORG_ID" ]    && log_error "ORG_ID required"
    [ -z "$IDENTITY" ]  && log_error "IDENTITY required"
    [ -z "$SECRET" ]    && log_error "SECRET required"

    # Validate mode
    [[ "$MODE" == "reenroll" || "$MODE" == "rekey" ]] || \
        log_error "Invalid MODE: $MODE. Use 'reenroll' or 'rekey'"

    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"

    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   Renewing ($MODE): ${IDENTITY}${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"

    if [ "$MODE" = "rekey" ]; then
        echo -e "${YELLOW}⚠️  RE-KEY mode: Old cert will be REVOKED, new key generated${NC}"
        echo -e "${YELLOW}Are you sure? (y/N):${NC}"
        read -r CONFIRM
        [[ "$CONFIRM" != "y" && "$CONFIRM" != "Y" ]] && {
            echo "Cancelled."
            exit 0
        }
    fi

    renew_identity "$ROOT_DIR" "$ORG_ID" "$IDENTITY" "$SECRET" "$TYPE" "$MODE"
}

# ─────────────────────────────────────────────────────────────
# LIST IDENTITIES
# ─────────────────────────────────────────────────────────────
do_list() {
    [ -z "$ORG_ID" ] && log_error "ORG_ID required"

    local INT_CA_PORT
    INT_CA_PORT=$(_get_interca_port "$ORG_ID")
    local INT_CA_PATH="$ROOT_DIR/network/crypto-material/fabric-ca/inter-$ORG_ID"
    local INT_TLS_CERT="$INT_CA_PATH/tls-cert.pem"
    local INT_CA_URL="https://interca.${ORG_ID}.internal:${INT_CA_PORT}"

    docker ps --format '{{.Names}}' | grep -q "interca.${ORG_ID}.internal" || \
        log_error "Intermediate CA for $ORG_ID not running!"

    [ -f "$INT_TLS_CERT" ] || log_error "Intermediate CA TLS cert not found"

    _enroll_interca_admin "$ROOT_DIR" "$ORG_ID" "$INT_CA_PORT"
    local CA_ADMIN_HOME
    CA_ADMIN_HOME=$(cat "/tmp/interca-admin-path-${ORG_ID}")

    export FABRIC_CA_CLIENT_HOME="$CA_ADMIN_HOME"

    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   Identities for: ${ORG_ID}${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
    echo ""

    fabric-ca-client identity list \
        --tls.certfiles "$INT_TLS_CERT" \
        --url "$INT_CA_URL" 2>/dev/null | \
        grep -E "Name:|Type:|Affiliation:|Max Enrollments:" | \
        sed 's/^/  /'

    rm -rf "$CA_ADMIN_HOME"

    # Also show local cert files
    echo ""
    echo -e "${CYAN}Local Certificates:${NC}"
    local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_ID}.internal"
    if [ -d "$ORG_DIR/users" ]; then
        for USER_DIR in "$ORG_DIR"/users/*/; do
            local UNAME
            UNAME=$(basename "$USER_DIR")
            local CERT="$USER_DIR/msp/signcerts/cert.pem"
            if [ -f "$CERT" ]; then
                local EXPIRY
                EXPIRY=$(openssl x509 -in "$CERT" -noout -enddate 2>/dev/null | cut -d= -f2)
                echo -e "  ${GREEN}✓${NC} $UNAME — expires: $EXPIRY"
            else
                echo -e "  ${RED}✗${NC} $UNAME — cert missing"
            fi
        done
    fi

    echo ""
    echo -e "${CYAN}Peers:${NC}"
    for PEER_DIR in "$ORG_DIR"/peers/*/; do
        local PNAME
        PNAME=$(basename "$PEER_DIR")
        local CERT="$PEER_DIR/msp/signcerts/cert.pem"
        if [ -f "$CERT" ]; then
            local EXPIRY
            EXPIRY=$(openssl x509 -in "$CERT" -noout -enddate 2>/dev/null | cut -d= -f2)
            echo -e "  ${GREEN}✓${NC} $PNAME — expires: $EXPIRY"
        fi
    done
    echo ""
}

# ─────────────────────────────────────────────────────────────
# CERT INFO — Show certificate details
# ─────────────────────────────────────────────────────────────
do_cert_info() {
    local IDENTITY=${3:-""}

    [ -z "$ORG_ID" ]    && log_error "ORG_ID required"
    [ -z "$IDENTITY" ]  && log_error "IDENTITY required (e.g. User1@buyer1.internal)"

    local ORG_DIR="$ROOT_DIR/network/crypto-material/peerOrganizations/${ORG_ID}.internal"
    local CERT=""

    # Check in users first
    if [ -f "$ORG_DIR/users/${IDENTITY}/msp/signcerts/cert.pem" ]; then
        CERT="$ORG_DIR/users/${IDENTITY}/msp/signcerts/cert.pem"
    # Check in peers
    elif [ -f "$ORG_DIR/peers/${IDENTITY}/msp/signcerts/cert.pem" ]; then
        CERT="$ORG_DIR/peers/${IDENTITY}/msp/signcerts/cert.pem"
    else
        log_error "Certificate not found for $IDENTITY in $ORG_ID"
    fi

    echo ""
    echo -e "${CYAN}Certificate Info: ${IDENTITY}${NC}"
    echo "────────────────────────────────────────"
    openssl x509 -in "$CERT" -noout \
        -subject -issuer -serial -dates -fingerprint
    echo "────────────────────────────────────────"
    echo "File: $CERT"
    echo ""
}

# ─────────────────────────────────────────────────────────────
# MAIN ROUTER
# ─────────────────────────────────────────────────────────────
case "$ACTION" in
    add-user)
        do_add_user "$@"
        ;;
    add-admin)
        do_add_admin "$@"
        ;;
    revoke)
        do_revoke "$@"
        ;;
    renew)
        do_renew "$@"
        ;;
    list)
        do_list
        ;;
    cert-info)
        do_cert_info "$@"
        ;;
    *)
        echo ""
        echo -e "${CYAN}RGL Identity Management${NC}"
        echo "════════════════════════════════════════"
        echo ""
        echo "Usage:"
        echo "  $0 add-user  <ORG_ID> <USERNAME>  [SECRET]          Add client user"
        echo "  $0 add-admin <ORG_ID> <ADMINNAME>  [SECRET]         Add admin user"
        echo "  $0 revoke    <ORG_ID> <IDENTITY>   [REASON]         Revoke certificate"
        echo "  $0 renew     <ORG_ID> <IDENTITY>   <SECRET> [TYPE]  Renew certificate"
        echo "  $0 list      <ORG_ID>                               List all identities"
        echo "  $0 cert-info <ORG_ID> <IDENTITY>                    Show cert details"
        echo ""
        echo "Examples:"
        echo "  $0 add-user  ak47 User2"
        echo "  $0 add-user  ak47 User3 my-custom-secret"
        echo "  $0 add-admin ak47 Admin2"
        echo "  $0 revoke    ak47 User2@ak47.internal superseded"
        echo "  $0 renew     ak47 User1@ak47.internal user1-ak47-secret client"
        echo "  $0 list      ak47"
        echo "  $0 cert-info ak47 User1@ak47.internal"
        echo ""
        exit 1
        ;;
esac