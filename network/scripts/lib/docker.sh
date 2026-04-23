#!/bin/bash
# =====================================================
# RGL Fabric Network — Docker Management for Buyer
# =====================================================

source "$(dirname "${BASH_SOURCE[0]}")/utils.sh"

start_buyer_containers() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local PEER_PORT=$3
    local COUCH_PORT=$4

    local BUYER_DOMAIN="${BUYER_ID}.internal"
    local TEMPLATE="$ROOT_DIR/network/templates/docker-compose-buyer.template.yaml"
    local COMPOSE_FILE="$ROOT_DIR/network/docker/docker-compose-${BUYER_ID}.yaml"
    local ENV_FILE="$ROOT_DIR/.env"

    log_step "DOCKER: Starting containers for $BUYER_ID"

    # Already running?
    if docker ps --format '{{.Names}}' | grep -q "peer0.${BUYER_DOMAIN}"; then
        log_success "Containers for $BUYER_ID already running — skipping"
        return 0
    fi

    # ── Template se compose file generate karo ────────────────
    local OPS_PORT
    OPS_PORT=$(get_next_ops_port)
    log_info "  Ops Port: $OPS_PORT"

    sed \
        -e "s|{{BUYER_ID}}|${BUYER_ID}|g" \
        -e "s|{{BUYER_DOMAIN}}|${BUYER_DOMAIN}|g" \
        -e "s|{{PEER_PORT}}|${PEER_PORT}|g" \
        -e "s|{{COUCH_PORT}}|${COUCH_PORT}|g" \
        -e "s|{{BUYER_MSP}}|${BUYER_ID^}MSP|g" \
        -e "s|{{OPS_PORT}}|${OPS_PORT}|g" \
        "$TEMPLATE" > "$COMPOSE_FILE"

    log_info "Docker compose file generated: $COMPOSE_FILE"

    # ── Containers start karo ─────────────────────────────────
    docker compose \
        --env-file "$ENV_FILE" \
        -f "$COMPOSE_FILE" \
        up -d

    # ── Wait for healthy ──────────────────────────────────────
    wait_for_container "couchdb0.${BUYER_DOMAIN}" 60

    log_success "Containers started for $BUYER_ID ✓"
    log_info "  Peer  : peer0.${BUYER_DOMAIN}:${PEER_PORT}"
    log_info "  CouchDB: http://localhost:${COUCH_PORT}/_utils"

    # ── Update RGL peer TLS roots (add buyer CA chain) ────────
    _update_rgl_tls_roots "$ROOT_DIR" "$BUYER_ID"
}

# ──────────────────────────────────────────────────────────────
# Update RGL peer's TLS root CAs to include all buyer TLS certs
# This enables gossip communication between RGL and buyer peers
# ──────────────────────────────────────────────────────────────
_update_rgl_tls_roots() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local CRYPTO_DIR="$ROOT_DIR/network/crypto-material"
    local RGL_TLS_DIR="$CRYPTO_DIR/peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls"
    local COMBINED_ROOTS="$RGL_TLS_DIR/ca-combined.crt"

    log_info "Updating RGL peer TLS roots with buyer CAs..."

    # Start with RGL's own original TLS CA cert
    if [ ! -f "$RGL_TLS_DIR/ca.crt.original" ]; then
        cp "$RGL_TLS_DIR/ca.crt" "$RGL_TLS_DIR/ca.crt.original"
    fi

    # Build combined TLS root: RGL + all buyers
    cp "$RGL_TLS_DIR/ca.crt.original" "$COMBINED_ROOTS"

    # Append all buyer TLS CA certs
    for BUYER_TLS in "$CRYPTO_DIR"/peerOrganizations/*/peers/peer0.*/tls/ca.crt; do
        # Skip RGL's own
        echo "$BUYER_TLS" | grep -q "rgl.internal" && continue
        # Skip if same file
        [ "$BUYER_TLS" = "$COMBINED_ROOTS" ] && continue

        if [ -f "$BUYER_TLS" ]; then
            echo "" >> "$COMBINED_ROOTS"
            cat "$BUYER_TLS" >> "$COMBINED_ROOTS"
        fi
    done

    # Replace RGL peer's ca.crt with combined
    cp "$COMBINED_ROOTS" "$RGL_TLS_DIR/ca.crt"

    log_success "RGL TLS roots updated (includes all buyer CAs) ✓"

    # Restart RGL peer to pick up new TLS roots
    log_info "Restarting RGL peer to apply new TLS roots..."
    docker restart peer0.rgl.internal 2>/dev/null || true

    # Wait for RGL peer to come back
    local RETRIES=0
    while [ $RETRIES -lt 30 ]; do
        if docker logs peer0.rgl.internal 2>&1 | tail -5 | grep -q "Started peer"; then
            break
        fi
        sleep 2
        RETRIES=$((RETRIES + 2))
    done

    log_success "RGL peer restarted with updated TLS roots ✓"
}

stop_buyer_containers() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local CLEAN=${3:-false}

    local COMPOSE_FILE="$ROOT_DIR/network/docker/docker-compose-${BUYER_ID}.yaml"
    local ENV_FILE="$ROOT_DIR/.env"

    [ ! -f "$COMPOSE_FILE" ] && return 0

    if $CLEAN; then
        docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" down -v
    else
        docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" down
    fi

    log_success "Containers stopped for $BUYER_ID"
}