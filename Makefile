SHELL := /bin/bash
ROOT_DIR  := $(shell pwd)
START_SCRIPT := ./network/scripts/start-network.sh
STOP_SCRIPT  := ./network/scripts/stop-network.sh
HOSTS_SCRIPT := ./network/scripts/setup-hosts.sh
ADD_BUYER    := ./network/scripts/add-buyer.sh
ADD_IDENTITY    := ./network/scripts/add-identity.sh
REFRESH_HOSTS   := ./network/scripts/refresh-hosts.sh

GREEN := \033[0;32m
CYAN  := \033[0;36m
RED   := \033[0;31m
NC    := \033[0m

.DEFAULT_GOAL := help

# ══════════════════════════════════════════════════════════════
# HELP
# ══════════════════════════════════════════════════════════════
.PHONY: help
help:
	@echo ""
	@echo -e "$(CYAN)RGL Fabric Network — Commands$(NC)"
	@echo "════════════════════════════════════════════════════"
	@echo ""
	@echo -e "$(GREEN)Network:$(NC)"
	@echo "  make setup                          → One-time setup"
	@echo "  make start                          → Start ALL (core + buyers + intCAs)"
	@echo "  make stop                           → Stop ALL (preserves data)"
	@echo "  make clean                          → Full wipe (removes everything)"
	@echo "  make restart                        → Stop + Start"
	@echo "  make status                         → Container status"
	@echo ""
	@echo -e "$(GREEN)Buyer Onboarding:$(NC)"
	@echo "  make add-buyer BUYER_ID=ak47 BUYER_NAME='AK47 Corp'"
	@echo "  make list-buyers"
	@echo ""
	@echo -e "$(GREEN)Identity Management:$(NC)"
	@echo "  make add-user ORG_ID=ak47 USERNAME=User2 [SECRET=...]"
	@echo "  make add-admin ORG_ID=ak47 ADMINNAME=Admin2 [SECRET=...]"
	@echo "  make list-identities ORG_ID=ak47"
	@echo "  make cert-info ORG_ID=ak47 IDENTITY=User1@ak47.internal"
	@echo ""
	@echo -e "$(GREEN)Certificate Lifecycle:$(NC)"
	@echo "  make revoke-identity ORG_ID=ak47 IDENTITY=User2@ak47.internal [REASON=superseded]"
	@echo "  make renew-identity ORG_ID=ak47 IDENTITY=User1@ak47.internal SECRET=... [TYPE=client] [MODE=reenroll]"
	@echo "  make rekey-identity ORG_ID=ak47 IDENTITY=User1@ak47.internal SECRET=... [TYPE=client]"
	@echo "  make audit-log ORG_ID=ak47"
	@echo ""
	@echo -e "$(GREEN)Chaincode:$(NC)"
	@echo "  make deploy-cc CHANNEL=ch-rgl-ak47 BUYER_ID=ak47"
	@echo ""
	@echo -e "$(GREEN)Logs:$(NC)"
	@echo "  make logs                           → All core logs"
	@echo "  make logs-peer                      → RGL peer logs"
	@echo "  make logs-ord                       → Orderer logs"
	@echo ""

# ══════════════════════════════════════════════════════════════
# NETWORK LIFECYCLE
# ══════════════════════════════════════════════════════════════
.PHONY: setup
setup:
	@chmod +x ./network/scripts/*.sh ./network/scripts/lib/*.sh
	@sudo $(HOSTS_SCRIPT)
	@echo -e "$(GREEN)[OK]$(NC) Setup done — run: make start"

.PHONY: start
start:
	@chmod +x $(START_SCRIPT)
	@bash $(START_SCRIPT)
	@echo ""
	@echo -e "$(CYAN)Refreshing /etc/hosts with Docker IPs...$(NC)"
	@bash $(REFRESH_HOSTS)

.PHONY: stop
stop:
	@chmod +x $(STOP_SCRIPT)
	@$(STOP_SCRIPT)

.PHONY: clean
clean:
	@chmod +x $(STOP_SCRIPT)
	@$(STOP_SCRIPT) --clean

.PHONY: restart
restart: stop start

.PHONY: refresh-hosts
refresh-hosts:
	@chmod +x $(REFRESH_HOSTS)
	@bash $(REFRESH_HOSTS)

.PHONY: status
status:
	@echo ""
	@echo -e "$(CYAN)All Containers:$(NC)"
	@docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | \
		grep -E "rgl|buyer|interca|orderer|ca\.|couchdb|dev-peer" || echo "  No containers running"
	@echo ""

# ══════════════════════════��═══════════════════════════════════
# BUYER ONBOARDING
# ══════════════════════════════════════════════════════════════
.PHONY: add-buyer
add-buyer:
	@[ -n "$(BUYER_ID)" ]   || { echo -e "$(RED)[ERROR]$(NC) BUYER_ID required"; exit 1; }
	@[ -n "$(BUYER_NAME)" ] || { echo -e "$(RED)[ERROR]$(NC) BUYER_NAME required"; exit 1; }
	@chmod +x $(ADD_BUYER) ./network/scripts/lib/*.sh $(REFRESH_HOSTS)
	@bash $(REFRESH_HOSTS)
	@$(ADD_BUYER) --buyer-id "$(BUYER_ID)" --buyer-name "$(BUYER_NAME)"

.PHONY: list-buyers
list-buyers:
	@echo ""
	@echo -e "$(CYAN)Registered Buyers:$(NC)"
	@echo "────────────────────────────────────────────────"
	@jq -r '.buyers[] | "  \(.id) | \(.name) | \(.channel) | Peer:\(.peerPort) | Couch:\(.couchPort) | \(.status)"' \
		./network/buyers.json 2>/dev/null || echo "  No buyers yet"
	@echo ""

# ══════════════════════════════════════════════════════════════
# IDENTITY MANAGEMENT
# ══════════════════════════════════════════════════════════════
.PHONY: add-user
add-user:
	@[ "$(ORG_ID)" ]  || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@[ "$(USERNAME)" ] || { echo -e "$(RED)[ERROR]$(NC) USERNAME required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) add-user "$(ORG_ID)" "$(USERNAME)" "$(SECRET)"

.PHONY: add-admin
add-admin:
	@[ "$(ORG_ID)" ]    || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@[ "$(ADMINNAME)" ] || { echo -e "$(RED)[ERROR]$(NC) ADMINNAME required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) add-admin "$(ORG_ID)" "$(ADMINNAME)" "$(SECRET)"

.PHONY: list-identities
list-identities:
	@[ "$(ORG_ID)" ] || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) list "$(ORG_ID)"

.PHONY: cert-info
cert-info:
	@[ "$(ORG_ID)" ]   || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@[ "$(IDENTITY)" ] || { echo -e "$(RED)[ERROR]$(NC) IDENTITY required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) cert-info "$(ORG_ID)" "$(IDENTITY)"

# ══════════════════════════════════════════════════════════════
# CERTIFICATE LIFECYCLE
# ══════════════════════════════════════════════════════════════
.PHONY: revoke-identity
revoke-identity:
	@[ "$(ORG_ID)" ]   || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@[ "$(IDENTITY)" ] || { echo -e "$(RED)[ERROR]$(NC) IDENTITY required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) revoke "$(ORG_ID)" "$(IDENTITY)" "$(REASON)"

.PHONY: renew-identity
renew-identity:
	@[ "$(ORG_ID)" ]   || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@[ "$(IDENTITY)" ] || { echo -e "$(RED)[ERROR]$(NC) IDENTITY required"; exit 1; }
	@[ "$(SECRET)" ]   || { echo -e "$(RED)[ERROR]$(NC) SECRET required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) renew "$(ORG_ID)" "$(IDENTITY)" "$(SECRET)" "$(TYPE)" "$(MODE)"

.PHONY: rekey-identity
rekey-identity:
	@[ "$(ORG_ID)" ]   || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@[ "$(IDENTITY)" ] || { echo -e "$(RED)[ERROR]$(NC) IDENTITY required"; exit 1; }
	@[ "$(SECRET)" ]   || { echo -e "$(RED)[ERROR]$(NC) SECRET required"; exit 1; }
	@chmod +x $(ADD_IDENTITY)
	@$(ADD_IDENTITY) renew "$(ORG_ID)" "$(IDENTITY)" "$(SECRET)" "$(TYPE)" "rekey"

.PHONY: audit-log
audit-log:
	@[ "$(ORG_ID)" ] || { echo -e "$(RED)[ERROR]$(NC) ORG_ID required"; exit 1; }
	@echo ""
	@echo -e "$(CYAN)Audit Log for $(ORG_ID):$(NC)"
	@echo "════════════════════════════════════════"
	@if [ -d "./network/audit/$(ORG_ID)" ]; then \
		for f in ./network/audit/$(ORG_ID)/*.json; do \
			echo ""; \
			jq -r '"[\(.action | ascii_upcase)] \(.identity) — \(.revoked_at // .renewed_at) — reason: \(.reason // .mode)"' "$$f" 2>/dev/null; \
		done; \
	else \
		echo "  No audit records"; \
	fi
	@echo ""

# ══════════════════════════════════════════════════════════════
# CHAINCODE
# ══════════════════════════════════════════════════════════════
.PHONY: deploy-cc
deploy-cc:
	@[ "$(CHANNEL)" ]  || { echo -e "$(RED)[ERROR]$(NC) CHANNEL required"; exit 1; }
	@[ "$(BUYER_ID)" ] || { echo -e "$(RED)[ERROR]$(NC) BUYER_ID required"; exit 1; }
	@chmod +x ./network/scripts/deploy-chaincode.sh
	@./network/scripts/deploy-chaincode.sh \
		--channel "$(CHANNEL)" \
		--buyer-id "$(BUYER_ID)"

# ══════════════════════════════════════════════════════════════
# LOGS
# ══════════════════════════════════════════════════════════════
.PHONY: logs
logs:
	@docker compose \
		-f ./network/docker/docker-compose-ca.yaml \
		-f ./network/docker/docker-compose-orderers.yaml \
		-f ./network/docker/docker-compose-rgl.yaml \
		logs -f --tail=20

.PHONY: logs-peer
logs-peer:
	@docker logs -f peer0.rgl.internal

.PHONY: logs-ord
logs-ord:
	@docker logs -f orderer0.rgl-network.internal

.PHONY: list-cas
list-cas:
	@echo ""
	@echo -e "$(CYAN)Running CAs:$(NC)"
	@docker ps --filter "name=ca" --filter "name=interca" \
		--format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
	@echo ""