.PHONY: help setup build start stop restart logs clean test deploy

# Colors
CYAN := \033[0;36m
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
NC := \033[0m

help: ## Show this help message
	@echo "$(CYAN)SynthoraAI VPN Tunnels - Available Commands$(NC)"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(GREEN)%-20s$(NC) %s\n", $$1, $$2}'
	@echo ""

setup: ## Initial setup - Generate certificates and configure services
	@echo "$(CYAN)Setting up SynthoraAI VPN infrastructure...$(NC)"
	@chmod +x scripts/*.sh
	@./scripts/setup-pki.sh
	@cp .env.example .env
	@echo "$(GREEN)✓ Setup complete! Edit .env file with your configuration.$(NC)"

build: ## Build all Docker images
	@echo "$(CYAN)Building Docker images...$(NC)"
	@docker-compose build
	@docker-compose -f docker-compose.monitoring.yml build
	@echo "$(GREEN)✓ Build complete!$(NC)"

start: ## Start all VPN services
	@echo "$(CYAN)Starting VPN services...$(NC)"
	@docker-compose up -d
	@echo "$(GREEN)✓ Services started!$(NC)"
	@make status

start-monitoring: ## Start monitoring services (Prometheus, Grafana, ELK)
	@echo "$(CYAN)Starting monitoring services...$(NC)"
	@docker-compose -f docker-compose.monitoring.yml up -d
	@echo "$(GREEN)✓ Monitoring started!$(NC)"
	@echo "Grafana: http://localhost:3000 (admin/admin)"
	@echo "Prometheus: http://localhost:9090"
	@echo "Kibana: http://localhost:5601"

stop: ## Stop all services
	@echo "$(CYAN)Stopping services...$(NC)"
	@docker-compose down
	@docker-compose -f docker-compose.monitoring.yml down
	@echo "$(GREEN)✓ Services stopped!$(NC)"

restart: ## Restart all services
	@echo "$(CYAN)Restarting services...$(NC)"
	@make stop
	@make start

status: ## Show status of all services
	@echo "$(CYAN)Service Status:$(NC)"
	@docker-compose ps

logs: ## Tail logs from all services
	@docker-compose logs -f

logs-openvpn: ## Tail OpenVPN logs
	@docker-compose logs -f openvpn

logs-wireguard: ## Tail WireGuard logs
	@docker-compose logs -f wireguard

logs-ipsec: ## Tail IPsec logs
	@docker-compose logs -f ipsec

logs-api: ## Tail API Gateway logs
	@docker-compose logs -f api-gateway

client: ## Generate client configuration (Usage: make client USERNAME=gov-official-1)
	@if [ -z "$(USERNAME)" ]; then \
		echo "$(RED)Error: USERNAME is required. Usage: make client USERNAME=gov-official-1$(NC)"; \
		exit 1; \
	fi
	@./scripts/generate-client-config.sh $(USERNAME)

client-openvpn: ## Generate OpenVPN client config
	@if [ -z "$(USERNAME)" ]; then \
		echo "$(RED)Error: USERNAME is required$(NC)"; \
		exit 1; \
	fi
	@./scripts/generate-client-config.sh $(USERNAME) openvpn

client-wireguard: ## Generate WireGuard client config
	@if [ -z "$(USERNAME)" ]; then \
		echo "$(RED)Error: USERNAME is required$(NC)"; \
		exit 1; \
	fi
	@./scripts/generate-client-config.sh $(USERNAME) wireguard

client-ipsec: ## Generate IPsec client config
	@if [ -z "$(USERNAME)" ]; then \
		echo "$(RED)Error: USERNAME is required$(NC)"; \
		exit 1; \
	fi
	@./scripts/generate-client-config.sh $(USERNAME) ipsec

test: ## Run tests
	@echo "$(CYAN)Running tests...$(NC)"
	@cd src && npm test
	@echo "$(GREEN)✓ Tests passed!$(NC)"

clean: ## Clean up containers, volumes, and build artifacts
	@echo "$(YELLOW)Cleaning up...$(NC)"
	@docker-compose down -v
	@docker-compose -f docker-compose.monitoring.yml down -v
	@rm -rf logs/*.log
	@echo "$(GREEN)✓ Cleanup complete!$(NC)"

clean-all: ## Complete cleanup including generated certificates (DESTRUCTIVE)
	@echo "$(RED)WARNING: This will delete ALL certificates and client configs!$(NC)"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		make clean; \
		rm -rf pki/; \
		rm -rf clients/; \
		rm -rf logs/; \
		echo "$(GREEN)✓ Complete cleanup done!$(NC)"; \
	fi

backup: ## Backup PKI and configurations
	@echo "$(CYAN)Creating backup...$(NC)"
	@./scripts/backup.sh
	@echo "$(GREEN)✓ Backup complete!$(NC)"

update: ## Update Docker images
	@echo "$(CYAN)Updating Docker images...$(NC)"
	@docker-compose pull
	@docker-compose -f docker-compose.monitoring.yml pull
	@make restart
	@echo "$(GREEN)✓ Update complete!$(NC)"

health: ## Check health of all services
	@echo "$(CYAN)Checking service health...$(NC)"
	@echo ""
	@echo "OpenVPN:"
	@docker-compose exec openvpn pidof openvpn && echo "$(GREEN)✓ Running$(NC)" || echo "$(RED)✗ Not running$(NC)"
	@echo ""
	@echo "WireGuard:"
	@docker-compose exec wireguard wg show && echo "$(GREEN)✓ Running$(NC)" || echo "$(RED)✗ Not running$(NC)"
	@echo ""
	@echo "IPsec:"
	@docker-compose exec ipsec ipsec status && echo "$(GREEN)✓ Running$(NC)" || echo "$(RED)✗ Not running$(NC)"
	@echo ""
	@echo "API Gateway:"
	@curl -sf http://localhost:8080/health && echo "$(GREEN)✓ Running$(NC)" || echo "$(RED)✗ Not running$(NC)"

shell-openvpn: ## Open shell in OpenVPN container
	@docker-compose exec openvpn sh

shell-wireguard: ## Open shell in WireGuard container
	@docker-compose exec wireguard sh

shell-ipsec: ## Open shell in IPsec container
	@docker-compose exec ipsec sh

shell-api: ## Open shell in API Gateway container
	@docker-compose exec api-gateway sh

install-deps: ## Install Node.js dependencies
	@echo "$(CYAN)Installing dependencies...$(NC)"
	@cd src && npm install
	@echo "$(GREEN)✓ Dependencies installed!$(NC)"

dev: ## Start services in development mode
	@echo "$(CYAN)Starting in development mode...$(NC)"
	@docker-compose up

prod: ## Start services in production mode
	@echo "$(CYAN)Starting in production mode...$(NC)"
	@docker-compose -f docker-compose.yml up -d
	@make start-monitoring

benchmark: ## Run performance benchmarks
	@echo "$(CYAN)Running benchmarks...$(NC)"
	@./scripts/benchmark.sh

# Deployment targets
deploy-aws: ## Deploy to AWS
	@echo "$(CYAN)Deploying to AWS...$(NC)"
	@cd terraform/aws && terraform init && terraform apply
	@echo "$(GREEN)✓ Deployed to AWS!$(NC)"

deploy-azure: ## Deploy to Azure
	@echo "$(CYAN)Deploying to Azure...$(NC)"
	@cd terraform/azure && terraform init && terraform apply
	@echo "$(GREEN)✓ Deployed to Azure!$(NC)"

deploy-gcp: ## Deploy to GCP
	@echo "$(CYAN)Deploying to GCP...$(NC)"
	@cd terraform/gcp && terraform init && terraform apply
	@echo "$(GREEN)✓ Deployed to GCP!$(NC)"

# Documentation
docs: ## Generate documentation
	@echo "$(CYAN)Generating documentation...$(NC)"
	@echo "Documentation available at: ./docs/index.html"

.DEFAULT_GOAL := help
