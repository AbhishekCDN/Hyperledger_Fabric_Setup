#!/bin/bash
# =====================================================
# RGL Fabric Network — Dynamic Buyer Onboarding
# ✅ Now with per-buyer Intermediate CA
# =====================================================

set -euo pipefail

# BAAD MEIN (temporarily for debug):
set -xuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib/utils.sh"
source "$SCRIPT_DIR/lib/crypto.sh"
source "$SCRIPT_DIR/lib/docker.sh"
source "$SCRIPT_DIR/lib/channel.sh"

export FABRIC_PROJECT_ROOT="$ROOT_DIR"
export PATH="$ROOT_DIR/bin:$PATH"
export FABRIC_CFG_PATH="$ROOT_DIR/network/config"

BUYER_ID=""
BUYER_NAME=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --buyer-id)   BUYER_ID="$2";   shift 2 ;;
        --buyer-name) BUYER_NAME="$2"; shift 2 ;;
        *)            log_error "Unknown argument: $1" ;;
    esac
done

validate_inputs() {
    log_step "Validating Inputs"

    [ -z "$BUYER_ID" ]   && log_error "--buyer-id required"
    [ -z "$BUYER_NAME" ] && log_error "--buyer-name required"
    [[ "$BUYER_ID" =~ ^[a-z0-9]+$ ]] || log_error "buyer-id must be lowercase alphanumeric"
    [[ "$BUYER_ID" == "rgl" ]]     && log_error "buyer-id 'rgl' is reserved"
    [[ "$BUYER_ID" == "orderer" ]] && log_error "buyer-id 'orderer' is reserved"

    check_jq
    command -v fabric-ca-client &>/dev/null || log_error "fabric-ca-client not found"
    command -v configtxgen      &>/dev/null || log_error "configtxgen not found"
    command -v peer             &>/dev/null || log_error "peer binary not found"
    command -v docker           &>/dev/null || log_error "docker not found"

    docker ps --format '{{.Names}}' | grep -q "orderer0.rgl-network.internal" || \
        log_error "RGL Network is not running! Run: make start"

    init_buyers_json "$ROOT_DIR"

    if buyer_exists "$ROOT_DIR" "$BUYER_ID"; then
        log_error "Buyer '$BUYER_ID' already exists!"
    fi

    BUYER_MSP="${BUYER_ID^}MSP"

    log_success "Inputs validated ✓"
    log_info "  Buyer ID   : $BUYER_ID"
    log_info "  Buyer Name : $BUYER_NAME"
    log_info "  Buyer MSP  : $BUYER_MSP"
    log_info "  Channel    : ch-rgl-${BUYER_ID}"
}

main() {
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   RGL — Adding New Buyer: ${BUYER_ID}$(printf '%*s' $((22-${#BUYER_ID})) '')║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"

    validate_inputs

    PEER_PORT=$(get_next_peer_port "$ROOT_DIR")
    COUCH_PORT=$(get_next_couch_port "$ROOT_DIR")
    log_info "  Peer Port  : $PEER_PORT"
    log_info "  CouchDB Port: $COUCH_PORT"

    # ── Phase 1: HOSTS FIRST (before crypto!) ────────────────
    log_step "HOSTS: Updating /etc/hosts"
    add_hosts_entry "peer0.${BUYER_ID}.internal"
    add_hosts_entry "couchdb0.${BUYER_ID}.internal"
    add_hosts_entry "interca.${BUYER_ID}.internal"
    log_success "/etc/hosts updated ✓"

    # ── Phase 2: Crypto (includes Intermediate CA setup) ──────
    generate_buyer_crypto "$ROOT_DIR" "$BUYER_ID" "$BUYER_NAME"

    # ── Phase 3: Docker containers ────────────────────────────
    start_buyer_containers "$ROOT_DIR" "$BUYER_ID" "$PEER_PORT" "$COUCH_PORT"

    # ── Phase 3b: Refresh /etc/hosts with actual Docker IPs ───
    log_step "HOSTS: Refreshing IPs after container start"
    refresh_hosts_entries "${BUYER_ID}.internal"
    refresh_hosts_entries "interca.${BUYER_ID}.internal"
    # Also refresh orderer IPs (they may have changed)
    refresh_hosts_entries "rgl-network.internal"
    refresh_hosts_entries "rgl.internal"
    log_success "/etc/hosts IPs refreshed ✓"
    INT_CA_PORT=$(_get_interca_port "$BUYER_ID" "$ROOT_DIR")
    # ── Phase 4: Channel setup ────────────────────────────────
    setup_buyer_channel "$ROOT_DIR" "$BUYER_ID" "$BUYER_MSP" "$PEER_PORT"

    # ── Phase 5: Registry update ──────────────────────────────
    log_step "REGISTRY: Saving buyer info"
    add_buyer_to_registry "$ROOT_DIR" "$BUYER_ID" "$BUYER_NAME" "$PEER_PORT" "$COUCH_PORT" "$INT_CA_PORT"
    echo ""
    echo -e "${GREEN}╔══════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║  🎉 BUYER ONBOARDED SUCCESSFULLY!                   ║${NC}"
    echo -e "${GREEN}║                                                      ║${NC}"
    echo -e "${GREEN}║  Buyer ID    : ${BUYER_ID}$(printf '%*s' $((38-${#BUYER_ID})) '')║${NC}"
    echo -e "${GREEN}║  Channel     : ch-rgl-${BUYER_ID}$(printf '%*s' $((33-${#BUYER_ID})) '')║${NC}"
    echo -e "${GREEN}║  Peer Port   : ${PEER_PORT}$(printf '%*s' $((38-${#PEER_PORT})) '')║${NC}"
    echo -e "${GREEN}║  CouchDB     : http://localhost:${COUCH_PORT}/_utils$(printf '%*s' $((13-${#COUCH_PORT})) '')║${NC}"
    echo -e "${GREEN}║  Inter CA    : interca.${BUYER_ID}.internal          ║${NC}"
    echo -e "${GREEN}╚══════════════════════════════════════════════════════╝${NC}"
    echo ""

    echo -e "${CYAN}Current Buyers:${NC}"
    jq -r '.buyers[] | "  → \(.id) | \(.name) | \(.channel) | Port:\(.peerPort)"' \
        "$ROOT_DIR/network/buyers.json"
    echo ""
}

main "$@"