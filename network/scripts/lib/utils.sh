# #!/bin/bash
# # =====================================================
# # RGL Fabric Network — Common Utility Functions
# # Source karo: source ./network/scripts/lib/utils.sh
# # =====================================================

# # ── Colors ────────────────────────────────────────────────────
# RED='\033[0;31m'
# GREEN='\033[0;32m'
# YELLOW='\033[1;33m'
# CYAN='\033[0;36m'
# BOLD='\033[1m'
# NC='\033[0m'

# log_info()    { echo -e "${CYAN}[INFO]${NC}    $1"; }
# log_success() { echo -e "${GREEN}[OK]${NC}      $1"; }
# log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $1"; }
# log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; exit 1; }
# log_step()    { echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════${NC}"; \
#                 echo -e "${BOLD}${CYAN}  $1${NC}"; \
#                 echo -e "${BOLD}${CYAN}══════════════════════════════════════════${NC}"; }

# # ── Project Paths ──────────────────────────────────────────────
# get_root_dir() {
#     echo "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# }

# # ── buyers.json Operations ────────────────────────────────────

# # buyers.json initialize karo
# init_buyers_json() {
#     local ROOT_DIR=$1
#     local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

#     # Directory exist kari?
#     mkdir -p "$(dirname "$BUYERS_FILE")"

#     # ✅ FIX: Empty ya missing dono cases handle karo
#     if [ ! -f "$BUYERS_FILE" ] || [ ! -s "$BUYERS_FILE" ]; then
#         echo '{"buyers":[]}' > "$BUYERS_FILE"
#         log_info "buyers.json initialized ✓"
#         return 0
#     fi

#     # ✅ FIX: Valid JSON hai? Corrupt bhi ho sakti hai
#     if ! jq empty "$BUYERS_FILE" 2>/dev/null; then
#         log_info "buyers.json corrupt — reinitializing"
#         echo '{"buyers":[]}' > "$BUYERS_FILE"
#     fi
# }

# # Buyer already exist karta hai?
# buyer_exists() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

#     [ ! -f "$BUYERS_FILE" ] && return 1
#     [ ! -s "$BUYERS_FILE" ] && return 1

#     jq -e --arg id "$BUYER_ID" \
#         '.buyers[] | select(.id == $id)' \
#         "$BUYERS_FILE" > /dev/null 2>&1
# }

# # Buyer registry mein add karo
# add_buyer_to_registry() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local BUYER_NAME=$3
#     local PEER_PORT=$4
#     local COUCH_PORT=$5
#     local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
#     local TIMESTAMP
#     TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

#     # ✅ FIX: File exist + valid JSON ensure karo
#     if [ ! -f "$BUYERS_FILE" ] || [ ! -s "$BUYERS_FILE" ]; then
#         echo '{"buyers":[]}' > "$BUYERS_FILE"
#         log_info "buyers.json re-initialized before write ✓"
#     fi

#     if ! jq empty "$BUYERS_FILE" 2>/dev/null; then
#         echo '{"buyers":[]}' > "$BUYERS_FILE"
#         log_info "buyers.json was corrupt — re-initialized ✓"
#     fi

#     # ✅ FIX: jq output capture
#     local TMP
#     TMP=$(jq \
#         --arg id        "$BUYER_ID" \
#         --arg name      "$BUYER_NAME" \
#         --arg channel   "ch-rgl-${BUYER_ID}" \
#         --argjson peerPort  "$PEER_PORT" \
#         --argjson couchPort "$COUCH_PORT" \
        # --argjson caPort    "$CA_PORT" \
        # --arg domain     "${BUYER_ID}.internal" \
#         --arg createdAt "$TIMESTAMP" \
#         '.buyers += [{
#             "id":        $id,
#             "name":      $name,
#             "channel":   $channel,
#             "peerPort":  $peerPort,
#             "couchPort": $couchPort,
#             "status":    "active",
#             "createdAt": $createdAt
#         }]' \
#         "$BUYERS_FILE" 2>&1)

#     local JQ_EXIT=$?

#     # ✅ FIX: jq error check
#     if [ $JQ_EXIT -ne 0 ]; then
#         echo -e "${RED}[ERROR]${NC}   jq failed (exit: $JQ_EXIT): $TMP"
#         exit 1
#     fi

#     # ✅ FIX: Empty output check
#     if [ -z "$TMP" ]; then
#         echo -e "${RED}[ERROR]${NC}   Registry update failed — jq returned empty output"
#         exit 1
#     fi

#     # ✅ FIX: Atomic write — temp file se replace karo
#     local TMP_FILE="${BUYERS_FILE}.tmp"
#     echo "$TMP" > "$TMP_FILE"
#     mv "$TMP_FILE" "$BUYERS_FILE"

#     log_success "Buyer $BUYER_ID added to registry"
# }

# # Buyer ki specific field get karo
# get_buyer_info() {
#     local ROOT_DIR=$1
#     local BUYER_ID=$2
#     local FIELD=$3
#     local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

#     [ ! -f "$BUYERS_FILE" ] && return 1
#     [ ! -s "$BUYERS_FILE" ] && return 1

#     jq -r --arg id "$BUYER_ID" --arg field "$FIELD" \
#         '.buyers[] | select(.id == $id) | .[$field]' \
#         "$BUYERS_FILE" 2>/dev/null
# }

# # Next available peer port get karo
# get_next_peer_port() {
#     local ROOT_DIR=$1
#     local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
#     local BASE_PORT=9051

#     # ✅ FIX: buyers.json se max port
#     local JSON_MAX=0
#     if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
#         JSON_MAX=$(jq -r \
#             '[.buyers[].peerPort] | if length == 0 then 0 else max end' \
#             "$BUYERS_FILE" 2>/dev/null || echo "0")
#         [ "$JSON_MAX" = "null" ] || [ -z "$JSON_MAX" ] && JSON_MAX=0
#     fi

#     # ✅ FIX: Actually running docker containers se bhi check karo
#     local DOCKER_MAX=0
#     DOCKER_MAX=$(docker ps --format '{{.Ports}}' 2>/dev/null \
#         | grep -oE '0\.0\.0\.0:[0-9]+->7051' \
#         | grep -oE ':[0-9]+' \
#         | grep -oE '[0-9]+' \
#         | sort -n | tail -1 || echo "0")
#     [ -z "$DOCKER_MAX" ] && DOCKER_MAX=0

#     # Dono mein se jo bada ho
#     local MAX_PORT
#     if [ "$JSON_MAX" -gt "$DOCKER_MAX" ]; then
#         MAX_PORT=$JSON_MAX
#     else
#         MAX_PORT=$DOCKER_MAX
#     fi

#     if [ "$MAX_PORT" -eq 0 ]; then
#         echo "$BASE_PORT"
#     else
#         # ✅ FIX: Next port find karo jo actually free ho
#         local NEXT_PORT=$((MAX_PORT + 1000))
#         while docker ps --format '{{.Ports}}' 2>/dev/null \
#             | grep -q "0\.0\.0\.0:${NEXT_PORT}->"; do
#             NEXT_PORT=$((NEXT_PORT + 1000))
#         done
#         echo "$NEXT_PORT"
#     fi
# }

# # Next available CouchDB port get karo
# get_next_couch_port() {
#     local ROOT_DIR=$1
#     local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
#     local BASE_PORT=6984

#     # ✅ FIX: buyers.json se max port
#     local JSON_MAX=0
#     if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
#         JSON_MAX=$(jq -r \
#             '[.buyers[].couchPort] | if length == 0 then 0 else max end' \
#             "$BUYERS_FILE" 2>/dev/null || echo "0")
#         [ "$JSON_MAX" = "null" ] || [ -z "$JSON_MAX" ] && JSON_MAX=0
#     fi

#     # ✅ FIX: Actually running docker containers se bhi check karo
#     local DOCKER_MAX=0
#     DOCKER_MAX=$(docker ps --format '{{.Ports}}' 2>/dev/null \
#         | grep -oE '0\.0\.0\.0:[0-9]+->5984' \
#         | grep -oE ':[0-9]+' \
#         | grep -oE '[0-9]+' \
#         | sort -n | tail -1 || echo "0")
#     [ -z "$DOCKER_MAX" ] && DOCKER_MAX=0

#     # Dono mein se jo bada ho
#     local MAX_PORT
#     if [ "$JSON_MAX" -gt "$DOCKER_MAX" ]; then
#         MAX_PORT=$JSON_MAX
#     else
#         MAX_PORT=$DOCKER_MAX
#     fi

#     if [ "$MAX_PORT" -eq 0 ]; then
#         echo "$BASE_PORT"
#     else
#         # ✅ FIX: Next port find karo jo actually free ho
#         local NEXT_PORT=$((MAX_PORT + 1000))
#         while docker ps --format '{{.Ports}}' 2>/dev/null \
#             | grep -q "0\.0\.0\.0:${NEXT_PORT}->"; do
#             NEXT_PORT=$((NEXT_PORT + 1000))
#         done
#         echo "$NEXT_PORT"
#     fi
# }

# # Container healthy hone ka wait karo
# wait_for_container() {
#     local CONTAINER=$1
#     local MAX_WAIT=${2:-60}
#     local WAITED=0

#     log_info "Waiting for $CONTAINER..."
#     while [ $WAITED -lt $MAX_WAIT ]; do
#         local STATUS
#         STATUS=$(docker inspect --format='{{.State.Health.Status}}' \
#             "$CONTAINER" 2>/dev/null || echo "none")

#         if [ "$STATUS" = "healthy" ]; then
#             log_success "$CONTAINER is healthy ✓"
#             return 0
#         elif [ "$STATUS" = "none" ]; then
#             local RUNNING
#             RUNNING=$(docker inspect --format='{{.State.Running}}' \
#                 "$CONTAINER" 2>/dev/null || echo "false")
#             if [ "$RUNNING" = "true" ]; then
#                 sleep 3
#                 log_success "$CONTAINER is running ✓"
#                 return 0
#             fi
#         fi

#         sleep 3
#         WAITED=$((WAITED + 3))
#         echo -ne "\r${CYAN}[INFO]${NC}    Waiting for $CONTAINER... ${WAITED}s/${MAX_WAIT}s"
#     done

#     echo ""
#     log_error "$CONTAINER did not start in ${MAX_WAIT}s"
# }

# # jq available hai?
# check_jq() {
#     command -v jq &>/dev/null || \
#         log_error "jq not found. Install: sudo apt-get install -y jq"
# }

# # /etc/hosts mein entry add/update karo (Docker container IP auto-detect)
# add_hosts_entry() {
#     local HOSTNAME=$1
#     local IP=${2:-""}

#     # Auto-detect Docker container IP if not provided
#     if [ -z "$IP" ]; then
#         local CONTAINER_NAME="$HOSTNAME"
#         IP=$(docker inspect "$CONTAINER_NAME"             --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'             2>/dev/null | head -1)
#     fi

#     # Fallback to 127.0.0.1 if still empty
#     if [ -z "$IP" ]; then
#         IP="127.0.0.1"
#         log_warn "/etc/hosts: Could not detect IP for $HOSTNAME — using 127.0.0.1"
#     fi

#     if grep -q "$HOSTNAME" /etc/hosts 2>/dev/null; then
#         # Update existing entry with correct IP
#         sudo sed -i "s/.*${HOSTNAME}/${IP} ${HOSTNAME}/" /etc/hosts
#         log_info "/etc/hosts: $HOSTNAME updated to $IP"
#         return 0
#     fi

#     echo "$IP $HOSTNAME" | sudo tee -a /etc/hosts > /dev/null
#     log_success "/etc/hosts: $HOSTNAME added ($IP)"
# }

# # /etc/hosts mein saare running containers ke IPs refresh karo
# refresh_hosts_entries() {
#     local PATTERN=${1:-""}
#     log_info "Refreshing /etc/hosts entries for Docker containers..."

#     while IFS= read -r line; do
#         local HOSTNAME IP NEW_IP
#         HOSTNAME=$(echo "$line" | awk '{print $2}')
#         IP=$(echo "$line" | awk '{print $1}')

#         [ -z "$HOSTNAME" ] && continue
#         [ "${HOSTNAME:0:1}" = "#" ] && continue

#         # Only process if pattern matches (or no pattern)
#         if [ -n "$PATTERN" ] && ! echo "$HOSTNAME" | grep -q "$PATTERN"; then
#             continue
#         fi

#         NEW_IP=$(docker inspect "$HOSTNAME"             --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'             2>/dev/null | head -1)

#         if [ -n "$NEW_IP" ] && [ "$NEW_IP" != "$IP" ]; then
#             sudo sed -i "s/.*${HOSTNAME}/${NEW_IP} ${HOSTNAME}/" /etc/hosts
#             log_info "/etc/hosts: $HOSTNAME updated $IP → $NEW_IP"
#         fi
#     done < /etc/hosts

#     log_success "/etc/hosts refresh complete ✓"
# }






#!/bin/bash
# =====================================================
# RGL Fabric Network — Common Utility Functions
# Source karo: source ./network/scripts/lib/utils.sh
# =====================================================

# ── Colors ────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log_info()    { echo -e "${CYAN}[INFO]${NC}    $1"; }
log_success() { echo -e "${GREEN}[OK]${NC}      $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; exit 1; }
log_step()    { echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════${NC}"; \
                echo -e "${BOLD}${CYAN}  $1${NC}"; \
                echo -e "${BOLD}${CYAN}══════════════════════════════════════════${NC}"; }

# ── Project Paths ──────────────────────────────────────────────
get_root_dir() {
    echo "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
}

# ── buyers.json Operations ────────────────────────────────────

# buyers.json initialize karo
init_buyers_json() {
    local ROOT_DIR=$1
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

    # Directory exist kari?
    mkdir -p "$(dirname "$BUYERS_FILE")"

    # ✅ FIX: Empty ya missing dono cases handle karo
    if [ ! -f "$BUYERS_FILE" ] || [ ! -s "$BUYERS_FILE" ]; then
        echo '{"buyers":[]}' > "$BUYERS_FILE"
        log_info "buyers.json initialized ✓"
        return 0
    fi

    # ✅ FIX: Valid JSON hai? Corrupt bhi ho sakti hai
    if ! jq empty "$BUYERS_FILE" 2>/dev/null; then
        log_info "buyers.json corrupt — reinitializing"
        echo '{"buyers":[]}' > "$BUYERS_FILE"
    fi
}

# Buyer already exist karta hai?
buyer_exists() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

    [ ! -f "$BUYERS_FILE" ] && return 1
    [ ! -s "$BUYERS_FILE" ] && return 1

    jq -e --arg id "$BUYER_ID" \
        '.buyers[] | select(.id == $id)' \
        "$BUYERS_FILE" > /dev/null 2>&1
}

# Buyer registry mein add karo
add_buyer_to_registry() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local BUYER_NAME=$3
    local PEER_PORT=$4
    local COUCH_PORT=$5
        local INTERCA_PORT=$6    # ← naya parameter add karo

    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
    local TIMESTAMP
    TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

    # ✅ FIX: File exist + valid JSON ensure karo
    if [ ! -f "$BUYERS_FILE" ] || [ ! -s "$BUYERS_FILE" ]; then
        echo '{"buyers":[]}' > "$BUYERS_FILE"
        log_info "buyers.json re-initialized before write ✓"
    fi

    if ! jq empty "$BUYERS_FILE" 2>/dev/null; then
        echo '{"buyers":[]}' > "$BUYERS_FILE"
        log_info "buyers.json was corrupt — re-initialized ✓"
    fi

    # ✅ FIX: jq output capture
    local TMP
   TMP=$(jq \
        --arg id        "$BUYER_ID" \
        --arg name      "$BUYER_NAME" \
        --arg channel   "ch-rgl-${BUYER_ID}" \
        --argjson peerPort    "$PEER_PORT" \
        --argjson couchPort   "$COUCH_PORT" \
        --argjson intercaPort "$INTERCA_PORT" \
        --arg domain    "${BUYER_ID}.internal" \
        --arg createdAt "$TIMESTAMP" \
        '.buyers += [{
            "id":          $id,
            "name":        $name,
            "channel":     $channel,
            "peerPort":    $peerPort,
            "couchPort":   $couchPort,
            "intercaPort": $intercaPort,
            "status":      "active",
            "createdAt":   $createdAt
        }]' \
        "$BUYERS_FILE" 2>&1)

    local JQ_EXIT=$?

    # ✅ FIX: jq error check
    if [ $JQ_EXIT -ne 0 ]; then
        echo -e "${RED}[ERROR]${NC}   jq failed (exit: $JQ_EXIT): $TMP"
        exit 1
    fi

    # ✅ FIX: Empty output check
    if [ -z "$TMP" ]; then
        echo -e "${RED}[ERROR]${NC}   Registry update failed — jq returned empty output"
        exit 1
    fi

    # ✅ FIX: Atomic write — temp file se replace karo
    local TMP_FILE="${BUYERS_FILE}.tmp"
    echo "$TMP" > "$TMP_FILE"
    mv "$TMP_FILE" "$BUYERS_FILE"

    log_success "Buyer $BUYER_ID added to registry"
}

# Buyer ki specific field get karo
get_buyer_info() {
    local ROOT_DIR=$1
    local BUYER_ID=$2
    local FIELD=$3
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"

    [ ! -f "$BUYERS_FILE" ] && return 1
    [ ! -s "$BUYERS_FILE" ] && return 1

    jq -r --arg id "$BUYER_ID" --arg field "$FIELD" \
        '.buyers[] | select(.id == $id) | .[$field]' \
        "$BUYERS_FILE" 2>/dev/null
}

# Next available peer port get karo
get_next_peer_port() {
    local ROOT_DIR=$1
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
    local BASE_PORT=9051

    # ✅ FIX: buyers.json se max port
    local JSON_MAX=0
    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        JSON_MAX=$(jq -r \
            '[.buyers[].peerPort] | if length == 0 then 0 else max end' \
            "$BUYERS_FILE" 2>/dev/null || echo "0")
        [ "$JSON_MAX" = "null" ] || [ -z "$JSON_MAX" ] && JSON_MAX=0
    fi

    # ✅ FIX: Actually running docker containers se bhi check karo (sirf peer ->7051)
    local DOCKER_MAX=0
    DOCKER_MAX=$(docker ps --format '{{.Names}}\t{{.Ports}}' 2>/dev/null \
        | grep -v "orderer" \
        | grep -oE '0\.0\.0\.0:[0-9]+->7051' \
        | grep -oE ':[0-9]+' \
        | grep -oE '[0-9]+' \
        | sort -n | tail -1 || echo "0")
    [ -z "$DOCKER_MAX" ] && DOCKER_MAX=0

    # Dono mein se jo bada ho
    local MAX_PORT
    if [ "$JSON_MAX" -gt "$DOCKER_MAX" ]; then
        MAX_PORT=$JSON_MAX
    else
        MAX_PORT=$DOCKER_MAX
    fi

    if [ "$MAX_PORT" -eq 0 ]; then
        echo "$BASE_PORT"
    else
        # ✅ FIX: Next port find karo jo actually free ho
        local NEXT_PORT=$((MAX_PORT + 1000))
        while docker ps --format '{{.Ports}}' 2>/dev/null \
            | grep -q "0\.0\.0\.0:${NEXT_PORT}->"; do
            NEXT_PORT=$((NEXT_PORT + 1000))
        done
        echo "$NEXT_PORT"
    fi
}

# Next available CouchDB port get karo
get_next_couch_port() {
    local ROOT_DIR=$1
    local BUYERS_FILE="$ROOT_DIR/network/buyers.json"
    local BASE_PORT=6984

    # ✅ FIX: buyers.json se max port
    local JSON_MAX=0
    if [ -f "$BUYERS_FILE" ] && [ -s "$BUYERS_FILE" ]; then
        JSON_MAX=$(jq -r \
            '[.buyers[].couchPort] | if length == 0 then 0 else max end' \
            "$BUYERS_FILE" 2>/dev/null || echo "0")
        [ "$JSON_MAX" = "null" ] || [ -z "$JSON_MAX" ] && JSON_MAX=0
    fi

    # ✅ FIX: Actually running docker containers se bhi check karo
    local DOCKER_MAX=0
    DOCKER_MAX=$(docker ps --format '{{.Ports}}' 2>/dev/null \
        | grep -oE '0\.0\.0\.0:[0-9]+->5984' \
        | grep -oE ':[0-9]+' \
        | grep -oE '[0-9]+' \
        | sort -n | tail -1 || echo "0")
    [ -z "$DOCKER_MAX" ] && DOCKER_MAX=0

    # Dono mein se jo bada ho
    local MAX_PORT
    if [ "$JSON_MAX" -gt "$DOCKER_MAX" ]; then
        MAX_PORT=$JSON_MAX
    else
        MAX_PORT=$DOCKER_MAX
    fi

    if [ "$MAX_PORT" -eq 0 ]; then
        echo "$BASE_PORT"
    else
        # ✅ FIX: Next port find karo jo actually free ho
        local NEXT_PORT=$((MAX_PORT + 1000))
        while true; do
            local OCCUPIED
            OCCUPIED=$(docker ps --format '{{.Ports}}' 2>/dev/null | grep -c "0\.0\.0\.0:${NEXT_PORT}->" || true)
            [ "${OCCUPIED:-0}" -eq 0 ] && break
            NEXT_PORT=$((NEXT_PORT + 1000))
        done
        echo "$NEXT_PORT"
    fi
}

# Container healthy hone ka wait karo
wait_for_container() {
    local CONTAINER=$1
    local MAX_WAIT=${2:-60}
    local WAITED=0

    log_info "Waiting for $CONTAINER..."
    while [ $WAITED -lt $MAX_WAIT ]; do
        local STATUS
        STATUS=$(docker inspect --format='{{.State.Health.Status}}' \
            "$CONTAINER" 2>/dev/null || echo "none")

        if [ "$STATUS" = "healthy" ]; then
            log_success "$CONTAINER is healthy ✓"
            return 0
        elif [ "$STATUS" = "none" ]; then
            local RUNNING
            RUNNING=$(docker inspect --format='{{.State.Running}}' \
                "$CONTAINER" 2>/dev/null || echo "false")
            if [ "$RUNNING" = "true" ]; then
                sleep 3
                log_success "$CONTAINER is running ✓"
                return 0
            fi
        fi

        sleep 3
        WAITED=$((WAITED + 3))
        echo -ne "\r${CYAN}[INFO]${NC}    Waiting for $CONTAINER... ${WAITED}s/${MAX_WAIT}s"
    done

    echo ""
    log_error "$CONTAINER did not start in ${MAX_WAIT}s"
}

# jq available hai?
check_jq() {
    command -v jq &>/dev/null || \
        log_error "jq not found. Install: sudo apt-get install -y jq"
}

# /etc/hosts mein entry add/update karo (Docker container IP auto-detect)
add_hosts_entry() {
    local HOSTNAME=$1
    local IP=${2:-""}

    # Auto-detect Docker container IP if not provided
    if [ -z "$IP" ]; then
        local CONTAINER_NAME="$HOSTNAME"
        # ✅ FIX: || true prevents set -e from killing script when container doesn't exist yet
        IP=$(docker inspect "$CONTAINER_NAME" \
            --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' \
            2>/dev/null | head -1) || true
    fi

    # Fallback to 127.0.0.1 if still empty
    if [ -z "$IP" ]; then
        IP="127.0.0.1"
        log_warn "/etc/hosts: Could not detect IP for $HOSTNAME — using 127.0.0.1"
    fi

    if grep -q "$HOSTNAME" /etc/hosts 2>/dev/null; then
        # Update existing entry with correct IP
        sudo sed -i "s/.*${HOSTNAME}/${IP} ${HOSTNAME}/" /etc/hosts
        log_info "/etc/hosts: $HOSTNAME updated to $IP"
        return 0
    fi

    echo "$IP $HOSTNAME" | sudo tee -a /etc/hosts > /dev/null
    log_success "/etc/hosts: $HOSTNAME added ($IP)"
}

# /etc/hosts mein saare running containers ke IPs refresh karo
refresh_hosts_entries() {
    local PATTERN=${1:-""}
    log_info "Refreshing /etc/hosts entries for Docker containers..."

    while IFS= read -r line; do
        local HOSTNAME IP NEW_IP
        HOSTNAME=$(echo "$line" | awk '{print $2}')
        IP=$(echo "$line" | awk '{print $1}')

        [ -z "$HOSTNAME" ] && continue
        [ "${HOSTNAME:0:1}" = "#" ] && continue

        # Only process if pattern matches (or no pattern)
        if [ -n "$PATTERN" ] && ! echo "$HOSTNAME" | grep -q "$PATTERN"; then
            continue
        fi

        # ✅ FIX: || true prevents set -e from killing script when container doesn't exist
        NEW_IP=$(docker inspect "$HOSTNAME" \
            --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' \
            2>/dev/null | head -1) || true

        if [ -n "$NEW_IP" ] && [ "$NEW_IP" != "$IP" ]; then
            sudo sed -i "s/.*${HOSTNAME}/${NEW_IP} ${HOSTNAME}/" /etc/hosts
            log_info "/etc/hosts: $HOSTNAME updated $IP → $NEW_IP"
        fi
    done < /etc/hosts

    log_success "/etc/hosts refresh complete ✓"
}
# Next available Operations port get karo
get_next_ops_port() {
    local BASE_PORT=17062
    local NEXT_PORT=$BASE_PORT

    while docker ps --format '{{.Ports}}' 2>/dev/null \
        | grep -q "0\.0\.0\.0:${NEXT_PORT}->"; do
        NEXT_PORT=$((NEXT_PORT + 1))
    done
    echo "$NEXT_PORT"
}
