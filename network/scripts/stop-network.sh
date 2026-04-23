#!/bin/bash
# =====================================================
# RGL Fabric Network — Stop ALL containers
# ✅ make stop  → docker compose stop (data preserved)
# ✅ make clean → docker compose down -v (full wipe)
# =====================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib/utils.sh"

CLEAN=false
[[ "${1:-}" == "--clean" ]] && CLEAN=true

main() {
    local ENV_FILE="$ROOT_DIR/.env"
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

    log_step "Stopping RGL Fabric Network"

    # ── Stop buyer containers ─────────────────────────────────
    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        local BUYER_IDS
        BUYER_IDS=$(jq -r '.buyers[].id' "$BUYERS_FILE" 2>/dev/null || true)

        local BID
        for BID in $BUYER_IDS; do
            # Buyer peer + couchdb
            local BUYER_COMPOSE="$ROOT_DIR/network/docker/docker-compose-${BID}.yaml"
            if [ -f "$BUYER_COMPOSE" ]; then
                log_info "Stopping buyer: $BID"
                if $CLEAN; then
                    docker compose --env-file "$ENV_FILE" -f "$BUYER_COMPOSE" down -v 2>/dev/null || true
                else
                    docker compose --env-file "$ENV_FILE" -f "$BUYER_COMPOSE" stop 2>/dev/null || true
                fi
            fi

            # Intermediate CA
            local INTERCA_COMPOSE="$ROOT_DIR/network/crypto-material/fabric-ca/inter-${BID}/docker-compose-interca.yaml"
            if [ -f "$INTERCA_COMPOSE" ]; then
                log_info "Stopping Intermediate CA: $BID"
                if $CLEAN; then
                    docker compose -f "$INTERCA_COMPOSE" down -v 2>/dev/null || true
                else
                    docker compose -f "$INTERCA_COMPOSE" stop 2>/dev/null || true
                fi
            fi
        done
    fi

    # ── Stop chaincode containers ─────────────────────────────
log_info "Stopping chaincode containers..."

CHAINCODES=$(docker ps --format '{{.Names}}' | grep "^dev-peer" || true)

if [ -n "$CHAINCODES" ]; then
    echo "$CHAINCODES" | while read -r CC; do
        if $CLEAN; then
            docker rm -f "$CC" 2>/dev/null || true
        else
            docker stop "$CC" 2>/dev/null || true
        fi
    done
fi
    # ── Stop core network ─────────────────────────────────────
    log_info "Stopping core network..."

    local CORE_FILES=(
        "$ROOT_DIR/network/docker/docker-compose-rgl.yaml"
        "$ROOT_DIR/network/docker/docker-compose-orderers.yaml"
        "$ROOT_DIR/network/docker/docker-compose-ca.yaml"
    )

    local CF
    for CF in "${CORE_FILES[@]}"; do
        if [ -f "$CF" ]; then
            if $CLEAN; then
                docker compose --env-file "$ENV_FILE" -f "$CF" down -v 2>/dev/null || true
            else
                docker compose --env-file "$ENV_FILE" -f "$CF" stop 2>/dev/null || true
            fi
        fi
    done

    # ── Clean mode: wipe everything ───────────────────────────
    if $CLEAN; then
        log_warn "CLEAN mode — wiping all data..."
        rm -rf "$ROOT_DIR/network/crypto-material/"
        rm -rf "$ROOT_DIR/network/channel-artifacts/"
        rm -rf "$ROOT_DIR/network/docker/docker-compose-buyer*.yaml"
        rm -rf "$ROOT_DIR/network/audit/"

        # Remove ALL containers (including stopped)
        docker ps -a --format '{{.Names}}' | grep -E "rgl|buyer|interca|orderer|ca\.|couchdb|dev-peer" | while read -r C; do
            docker rm -f "$C" 2>/dev/null || true
        done

        # Remove volumes
        docker volume ls -q | grep -E "rgl|buyer|orderer|peer0|couchdb" | while read -r V; do
            docker volume rm "$V" 2>/dev/null || true
        done

        echo '{"buyers":[]}' > "$ROOT_DIR/network/buyers.json"
        log_success "All data wiped ✓"
    fi

    echo ""
    log_success "══════════════════════════════════════════"
    if $CLEAN; then
        log_success "  Network STOPPED + DATA WIPED"
    else
        log_success "  Network STOPPED (data preserved)"
        log_info  "  Run 'make start' to resume"
    fi
    log_success "══════════════════════════════════════════"
}

main "$@"