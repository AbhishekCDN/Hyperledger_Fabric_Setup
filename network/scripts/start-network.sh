#!/bin/bash
# =====================================================
# RGL Fabric Network — Start ALL containers
# ✅ Uses docker compose start (for stopped containers)
# ✅ Uses docker compose up -d (if not created yet)
# ✅ Preserves channel data + ledger
# =====================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib/utils.sh"

export PATH="$ROOT_DIR/bin:$PATH"
export FABRIC_CFG_PATH="$ROOT_DIR/network/config"

_compose_start() {
    local COMPOSE_FILE=$1
    local ENV_FILE=${2:-""}
    local ENV_ARG=""
    [ -n "$ENV_FILE" ] && ENV_ARG="--env-file $ENV_FILE"

    # Try 'start' first (for stopped containers), fallback to 'up -d'
    if docker compose $ENV_ARG -f "$COMPOSE_FILE" start 2>/dev/null; then
        return 0
    else
        docker compose $ENV_ARG -f "$COMPOSE_FILE" up -d 2>&1 | grep -v "WARN\|orphan" || true
    fi
}

main() {
    local ENV_FILE="$ROOT_DIR/.env"
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

    log_step "Starting RGL Fabric Network"

    # ── PHASE 1: Core Network ─────────────────────────────────
    log_info "Starting core network containers..."

    if [ -f "$ROOT_DIR/network/docker/docker-compose-ca.yaml" ]; then
        _compose_start "$ROOT_DIR/network/docker/docker-compose-ca.yaml" "$ENV_FILE"
        log_success "CA started ✓"
    fi

    sleep 3

    if [ -f "$ROOT_DIR/network/docker/docker-compose-orderers.yaml" ]; then
        _compose_start "$ROOT_DIR/network/docker/docker-compose-orderers.yaml" "$ENV_FILE"
        log_success "Orderers started ✓"
    fi

    if [ -f "$ROOT_DIR/network/docker/docker-compose-rgl.yaml" ]; then
        _compose_start "$ROOT_DIR/network/docker/docker-compose-rgl.yaml" "$ENV_FILE"
        log_success "RGL Peer started ✓"
    fi

    log_info "Waiting for core network to stabilize..."
    sleep 5

    # ── PHASE 2: Intermediate CAs ────────────────────────────
    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        local BUYER_COUNT
        BUYER_COUNT=$(jq '.buyers | length' "$BUYERS_FILE" 2>/dev/null || echo "0")

        if [ "$BUYER_COUNT" -gt 0 ]; then
            log_step "Starting Intermediate CAs for $BUYER_COUNT buyer(s)"

            local BID
            for BID in $(jq -r '.buyers[].id' "$BUYERS_FILE" 2>/dev/null); do
                _start_interca "$BID"
            done
        fi
    fi

    # ── PHASE 3: Buyer Containers ─────────────────────────────
    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        local BUYER_COUNT
        BUYER_COUNT=$(jq '.buyers | length' "$BUYERS_FILE" 2>/dev/null || echo "0")

        if [ "$BUYER_COUNT" -gt 0 ]; then
            log_step "Starting Buyer Containers ($BUYER_COUNT buyer(s))"

            local BID
            for BID in $(jq -r '.buyers[].id' "$BUYERS_FILE" 2>/dev/null); do
                _start_buyer "$BID"
            done
        fi
    fi

    # ── PHASE 4: Verify ──────────────────────────────────────
    sleep 5
    log_step "Verifying channel membership"
    _verify_channels

    # ── PHASE 5: Summary ──────────────────────────────────────
    _print_summary
}

_start_interca() {
    local BID=$1
    local INTERCA_COMPOSE="$ROOT_DIR/network/crypto-material/fabric-ca/inter-${BID}/docker-compose-interca.yaml"

    if [ ! -f "$INTERCA_COMPOSE" ]; then
        log_warn "No compose file for Intermediate CA: $BID"
        return 0
    fi

    if docker ps --format '{{.Names}}' | grep -q "interca.${BID}.internal"; then
        log_info "Intermediate CA for $BID already running — skipping"
        return 0
    fi

    log_info "Starting Intermediate CA for $BID..."
    _compose_start "$INTERCA_COMPOSE"

    local RETRIES=0
    while [ $RETRIES -lt 30 ]; do
        if docker logs "interca.${BID}.internal" 2>&1 | grep -q "Listening on"; then
            break
        fi
        sleep 2
        RETRIES=$((RETRIES + 2))
    done

    if docker ps --format '{{.Names}}' | grep -q "interca.${BID}.internal"; then
        log_success "Intermediate CA for $BID started ✓"
    else
        log_warn "Intermediate CA for $BID failed to start"
    fi
}

_start_buyer() {
    local BID=$1
    local ENV_FILE="$ROOT_DIR/.env"
    local BUYER_COMPOSE="$ROOT_DIR/network/docker/docker-compose-${BID}.yaml"

    if [ ! -f "$BUYER_COMPOSE" ]; then
        log_warn "No compose file for buyer: $BID"
        return 0
    fi

    if docker ps --format '{{.Names}}' | grep -q "peer0.${BID}.internal"; then
        log_info "Buyer $BID containers already running — skipping"
        return 0
    fi

    log_info "Starting buyer containers: $BID..."
    _compose_start "$BUYER_COMPOSE" "$ENV_FILE"

    local RETRIES=0
    while [ $RETRIES -lt 30 ]; do
        local STATUS
        STATUS=$(docker inspect --format='{{.State.Status}}' \
            "peer0.${BID}.internal" 2>/dev/null || echo "missing")
        if [ "$STATUS" = "running" ]; then
            break
        fi
        sleep 2
        RETRIES=$((RETRIES + 2))
    done

    if docker ps --format '{{.Names}}' | grep -q "peer0.${BID}.internal"; then
        log_success "Buyer $BID containers started ✓"
    else
        log_warn "Buyer $BID peer may have crashed — check: docker logs peer0.${BID}.internal"
    fi
}

_verify_channels() {
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"

    [ -f "$BUYERS_FILE" ] || return 0

    local LINE
    while IFS= read -r LINE; do
        local BID CHANNEL PPORT
        BID=$(echo "$LINE" | awk '{print $1}')
        CHANNEL=$(echo "$LINE" | awk '{print $2}')
        PPORT=$(echo "$LINE" | awk '{print $3}')

        local BUYER_DOMAIN="${BID}.internal"

        export CORE_PEER_LOCALMSPID="${BID^}MSP"
        export CORE_PEER_MSPCONFIGPATH="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/users/Admin@${BUYER_DOMAIN}/msp"
        export CORE_PEER_ADDRESS="peer0.${BUYER_DOMAIN}:${PPORT}"
        export CORE_PEER_TLS_ENABLED=true
        export CORE_PEER_TLS_ROOTCERT_FILE="$CRYPTO_DIR/peerOrganizations/${BUYER_DOMAIN}/peers/peer0.${BUYER_DOMAIN}/tls/ca.crt"

        if peer channel list 2>/dev/null | grep -q "^${CHANNEL}$"; then
            log_success "$BID peer joined $CHANNEL ✓"
        else
            log_warn "$BID peer NOT in $CHANNEL — may need channel rejoin"
        fi
    done < <(jq -r '.buyers[] | "\(.id) \(.channel) \(.peerPort)"' "$BUYERS_FILE" 2>/dev/null)
}

_print_summary() {
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

    echo ""
    log_success "══════════════════════════════════════════════════"
    log_success "  RGL Fabric Network — STARTED"
    log_success "══════════════════════════════════════════════════"
    echo ""

    log_info "Core:"
    docker ps --format "  {{.Names}}  {{.Status}}" | grep -E "ca\.rgl|tlsca|orderer|peer0\.rgl|couchdb0\.rgl" || true
    echo ""

    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        local BUYER_COUNT
        BUYER_COUNT=$(jq '.buyers | length' "$BUYERS_FILE" 2>/dev/null || echo "0")

        if [ "$BUYER_COUNT" -gt 0 ]; then
            log_info "Buyers ($BUYER_COUNT):"

            local BID
            for BID in $(jq -r '.buyers[].id' "$BUYERS_FILE" 2>/dev/null); do
                local INTERCA_STATUS="❌"
                local PEER_STATUS="❌"
                local COUCH_STATUS="❌"

                docker ps --format '{{.Names}}' | grep -q "interca.${BID}.internal" && INTERCA_STATUS="✅"
                docker ps --format '{{.Names}}' | grep -q "peer0.${BID}.internal" && PEER_STATUS="✅"
                docker ps --format '{{.Names}}' | grep -q "couchdb0.${BID}.internal" && COUCH_STATUS="✅"

                echo "  ${BID}: IntCA=${INTERCA_STATUS}  Peer=${PEER_STATUS}  CouchDB=${COUCH_STATUS}"
            done
            echo ""
        fi
    fi

    log_info "Chaincode:"
    local CC_COUNT
    CC_COUNT=$(docker ps --format '{{.Names}}' | grep -c "^dev-peer" || echo "0")
    if [ "$CC_COUNT" -gt 0 ]; then
        docker ps --format "  {{.Names}}  {{.Status}}" | grep "dev-peer" || true
    else
        log_warn "  No chaincode containers — will auto-start on first invoke"
    fi
    echo ""
}

main "$@"