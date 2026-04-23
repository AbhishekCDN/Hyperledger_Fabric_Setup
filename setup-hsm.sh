# network/scripts/setup-hsm.sh

#!/bin/bash
set -euo pipefail

HSM_LIB="/usr/lib/softhsm/libsofthsm2.so"
HSM_PIN="${HSM_PIN:-1234}"
HSM_SO_PIN="${HSM_SO_PIN:-5678}"
HSM_CONF="/etc/softhsm/softhsm2.conf"

echo "Installing SoftHSM2..."
sudo apt install -y softhsm2 opensc

# config dir#!/bin/bash
# =====================================================
# RGL Fabric Network — SoftHSM2 Setup
# Run once before onboarding any organization
#
# Usage:
#   ./network/scripts/setup-hsm.sh
# =====================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/network/scripts/lib/utils.sh"

HSM_LIB="${HSM_LIB:-/usr/lib/softhsm/libsofthsm2.so}"
HSM_PIN="${HSM_PIN:-1234}"
HSM_SO_PIN="${HSM_SO_PIN:-5678}"
HSM_TOKEN_DIR="$HOME/.softhsm2/tokens"
HSM_CONF_DIR="$HOME/.config/softhsm2"
HSM_CONF="$HSM_CONF_DIR/softhsm2.conf"

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   RGL — SoftHSM2 Setup                      ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
echo ""

# ── Step 1: Install ───────────────────────────────────────────
log_step "Installing SoftHSM2..."
if command -v softhsm2-util &>/dev/null; then
    log_success "SoftHSM2 already installed ✓"
else
    sudo apt-get update -qq
    sudo apt-get install -y softhsm2 opensc
    log_success "SoftHSM2 installed ✓"
fi

# ── Step 2: Config dir ────────────────────────────────────────
log_step "Setting up SoftHSM2 config..."
mkdir -p "$HSM_TOKEN_DIR"
mkdir -p "$HSM_CONF_DIR"

cat > "$HSM_CONF" << EOF
directories.tokendir = $HSM_TOKEN_DIR
objectstore.backend = file
log.level = INFO
EOF

export SOFTHSM2_CONF="$HSM_CONF"
log_success "Config written: $HSM_CONF ✓"

# ── Step 3: Verify library ────────────────────────────────────
log_step "Verifying HSM library..."
if [ ! -f "$HSM_LIB" ]; then
    # Try alternate path
    ALT_LIB=$(find /usr -name "libsofthsm2.so" 2>/dev/null | head -1)
    if [ -n "$ALT_LIB" ]; then
        log_warn "Library found at: $ALT_LIB"
        log_warn "Set HSM_LIB=$ALT_LIB in your environment"
        HSM_LIB="$ALT_LIB"
    else
        log_error "libsofthsm2.so not found! Try: sudo apt install softhsm2"
    fi
fi
log_success "HSM library: $HSM_LIB ✓"

# ── Step 4: Test token create ─────────────────────────────────
log_step "Testing HSM token creation..."
if softhsm2-util --show-slots 2>/dev/null | grep -q "Label:.*fabric-test"; then
    log_info "Test token already exists — skipping"
else
    softhsm2-util --init-token --free \
        --label "fabric-test" \
        --pin "$HSM_PIN" \
        --so-pin "$HSM_SO_PIN"
    log_success "Test token created ✓"
fi

# ── Step 5: Verify fabric-ca-client PKCS11 support ───────────
log_step "Checking fabric-ca-client PKCS11 support..."
if fabric-ca-client version 2>/dev/null | grep -qi "pkcs11\|hsm"; then
    log_success "fabric-ca-client has PKCS11 support ✓"
else
    log_warn "fabric-ca-client may not have PKCS11 support"
    log_warn "If keys are not going to HSM, rebuild with: tags=pkcs11"
fi

# ── Summary ───────────────────────────────────────────────────
echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   SoftHSM2 Ready!                           ║${NC}"
echo -e "${GREEN}║                                             ║${NC}"
echo -e "${GREEN}║  Library : $HSM_LIB${NC}"
echo -e "${GREEN}║  Config  : $HSM_CONF${NC}"
echo -e "${GREEN}║  Tokens  : $HSM_TOKEN_DIR${NC}"
echo -e "${GREEN}║  PIN     : $HSM_PIN (change via HSM_PIN env)║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${CYAN}Next steps:${NC}"
echo "  1. Run: make onboard-org (keys will auto-go to HSM)"
echo "  2. Verify: pkcs11-tool --module $HSM_LIB --pin $HSM_PIN --list-objects"
echo ""
mkdir -p "$HOME/.config/softhsm2"
cat > "$HOME/.config/softhsm2/softhsm2.conf" << EOF
directories.tokendir = $HOME/.softhsm2/tokens/
objectstore.backend = file
log.level = INFO
EOF

mkdir -p "$HOME/.softhsm2/tokens"

echo "SoftHSM2 ready ✓"
echo "Library: $HSM_LIB"
echo "Config:  $HOME/.config/softhsm2/softhsm2.conf"