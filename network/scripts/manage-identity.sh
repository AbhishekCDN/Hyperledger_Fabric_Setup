#!/bin/bash
# =====================================================
# Identity Management — Revoke / Renew wrapper
# Usage:
#   ./manage-identity.sh revoke <ORG_ID> <IDENTITY> [REASON]
#   ./manage-identity.sh renew  <ORG_ID> <IDENTITY> <SECRET> [TYPE]
# =====================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib/utils.sh"
source "$SCRIPT_DIR/lib/crypto.sh"

export PATH="$ROOT_DIR/bin:$PATH"

ACTION=${1:-""}
ORG_ID=${2:-""}
IDENTITY=${3:-""}

case "$ACTION" in
    revoke)
        REASON=${4:-"unspecified"}
        [ -z "$ORG_ID" ] || [ -z "$IDENTITY" ] && \
            log_error "Usage: $0 revoke <ORG_ID> <IDENTITY> [REASON]"
        revoke_identity "$ROOT_DIR" "$ORG_ID" "$IDENTITY" "$REASON"
        ;;
renew)
    SECRET=${4:-""}
    TYPE=${5:-"client"}
    MODE=${6:-"reenroll"}
    [ -z "$ORG_ID" ] || [ -z "$IDENTITY" ] || [ -z "$SECRET" ] && \
        log_error "Usage: $0 renew <ORG_ID> <IDENTITY> <SECRET> [TYPE] [MODE]"
    renew_identity "$ROOT_DIR" "$ORG_ID" "$IDENTITY" "$SECRET" "$TYPE" "$MODE"
    ;;
    *)
        echo "Usage:"
        echo "  $0 revoke <ORG_ID> <IDENTITY> [REASON]"
        echo "  $0 renew  <ORG_ID> <IDENTITY> <SECRET> [TYPE] [MODE]"
        exit 1
        ;;
esac