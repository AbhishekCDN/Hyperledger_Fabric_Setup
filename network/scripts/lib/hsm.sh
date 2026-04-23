# network/scripts/lib/hsm.sh

HSM_LIB="/usr/lib/softhsm/libsofthsm2.so"
HSM_PIN="${HSM_PIN:-1234}"
HSM_SO_PIN="${HSM_SO_PIN:-5678}"

# ─── Token initialize karo ───────────────────────────────────
init_hsm_token() {
    local LABEL=$1

    if softhsm2-util --show-slots 2>/dev/null | grep -q "Label:.*$LABEL"; then
        log_info "HSM token '$LABEL' already exists — skipping"
        return 0
    fi

    log_info "Creating HSM token: $LABEL"
    softhsm2-util --init-token --free \
        --label "$LABEL" \
        --pin "$HSM_PIN" \
        --so-pin "$HSM_SO_PIN" || {
            log_error "HSM token init failed for $LABEL"
        }
    log_success "HSM token '$LABEL' created ✓"
}

# ─── PKCS11 config block return karo ─────────────────────────
hsm_bccsp_config() {
    local LABEL=$1
    cat << EOF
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
}

# ─── Docker compose env inject karo ──────────────────────────
hsm_docker_env() {
    local LABEL=$1
    cat << EOF
      - SOFTHSM2_CONF=/etc/softhsm2/softhsm2.conf
      - HSM_LABEL=$LABEL
      - HSM_PIN=$HSM_PIN
EOF
}

# ─── Docker volume mount for HSM ─────────────────────────────
hsm_docker_volume() {
    cat << EOF
      - $HOME/.softhsm2:/etc/softhsm2
      - $HOME/.config/softhsm2/softhsm2.conf:/etc/softhsm2/softhsm2.conf
EOF
}