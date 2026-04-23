#!/bin/bash
# =====================================================
# Generate Private Data Collection Config
#
# Usage:
#   ./generate-collections.sh --channel ch-rgl-buyer1 --buyers buyer1
#   ./generate-collections.sh --channel ch-rgl-multi --buyers buyer1,buyer2,buyer3
# =====================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()    { echo -e "${CYAN}[INFO]${NC}    $1"; }
log_success() { echo -e "${GREEN}[OK]${NC}      $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

CHANNEL_NAME=""
BUYER_IDS=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --channel) CHANNEL_NAME="$2"; shift 2 ;;
        --buyers)  BUYER_IDS="$2";    shift 2 ;;
        *) log_error "Unknown arg: $1" ;;
    esac
done

[ -z "$CHANNEL_NAME" ] && log_error "--channel required"
[ -z "$BUYER_IDS" ]    && log_error "--buyers required (comma-separated)"

# Create output directory
mkdir -p "$ROOT_DIR/network/channel-artifacts"
OUTPUT_FILE="$ROOT_DIR/network/channel-artifacts/${CHANNEL_NAME}-collections.json"

log_info "Generating Private Data Collection config..."
log_info "  Channel: $CHANNEL_NAME"
log_info "  Buyers:  $BUYER_IDS"

IFS=',' read -ra BUYERS <<< "$BUYER_IDS"

# Build JSON using jq for proper formatting
COLLECTIONS="[]"

for BUYER in "${BUYERS[@]}"; do
    # Capitalize first letter for MSP
    BUYER_MSP="$(echo "${BUYER:0:1}" | tr '[:lower:]' '[:upper:]')${BUYER:1}MSP"
    COLLECTION_NAME="private-rgl-${BUYER}"

    log_info "  Collection: $COLLECTION_NAME → RGLMSP + $BUYER_MSP"

    COLLECTIONS=$(echo "$COLLECTIONS" | jq \
        --arg name "$COLLECTION_NAME" \
        --arg policy "OR('RGLMSP.member', '${BUYER_MSP}.member')" \
        --arg endorsePolicy "AND('RGLMSP.peer', '${BUYER_MSP}.peer')" \
        '. += [{
            "name": $name,
            "policy": $policy,
            "requiredPeerCount": 1,
            "maxPeerCount": 3,
            "blockToLive": 0,
            "memberOnlyRead": true,
            "memberOnlyWrite": true,
            "endorsementPolicy": {
                "signaturePolicy": $endorsePolicy
            }
        }]')
done

# Add audit-log collection (all orgs can read)
AUDIT_POLICY="OR('RGLMSP.member'"
for BUYER in "${BUYERS[@]}"; do
    BUYER_MSP="$(echo "${BUYER:0:1}" | tr '[:lower:]' '[:upper:]')${BUYER:1}MSP"
    AUDIT_POLICY+=", '${BUYER_MSP}.member'"
done
AUDIT_POLICY+=")"

COLLECTIONS=$(echo "$COLLECTIONS" | jq \
    --arg policy "$AUDIT_POLICY" \
    '. += [{
        "name": "audit-log",
        "policy": $policy,
        "requiredPeerCount": 1,
        "maxPeerCount": 5,
        "blockToLive": 0,
        "memberOnlyRead": true,
        "memberOnlyWrite": false
    }]')

# Write to file
echo "$COLLECTIONS" | jq '.' > "$OUTPUT_FILE"

log_success "Collections config written: $OUTPUT_FILE"
echo ""
echo -e "${CYAN}── Generated Collections ──${NC}"
echo "$COLLECTIONS" | jq -r '.[] | "  \(.name)"'
echo ""