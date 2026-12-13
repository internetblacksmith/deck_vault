.DEFAULT_GOAL := menu

# Colors
CYAN    := \033[36m
GREEN   := \033[32m
YELLOW  := \033[33m
DIM     := \033[2m
BOLD    := \033[1m
RESET   := \033[0m

# ── Vault (Rails) ────────────────────────────────────────────
vault-server:
	cd vault && bin/dev

vault-redis:
	docker compose up -d redis

vault-console:
	cd vault && bundle exec rails console

vault-test:
	cd vault && bin/rails tailwindcss:build && bundle exec rspec

vault-cucumber:
	cd vault && bin/rails tailwindcss:build && bundle exec cucumber

vault-lint:
	cd vault && bin/rubocop -A

vault-db-migrate:
	cd vault && bundle exec rails db:migrate

vault-routes:
	cd vault && bundle exec rails routes

# ── Showcase (Astro) ─────────────────────────────────────────
showcase-dev:
	cd showcase && npm run dev

showcase-build:
	cd showcase && npm run build

showcase-preview:
	cd showcase && npm run preview

showcase-import:
	cd showcase && npm run import

# ── Production (Docker) ──────────────────────────────────────
PROD_COMPOSE := docker compose --env-file .env.production -f docker-compose.prod.yml

prod-setup:
	@if [ -f .env.production ]; then \
		echo ".env.production already exists, leaving it alone"; \
	else \
		token=$$(openssl rand -hex 8); \
		sed -e "s/^SECRET_KEY_BASE=$$/SECRET_KEY_BASE=$$(openssl rand -hex 64)/" \
		    -e "s/^DECK_VAULT_SIGN_UP_TOKEN=$$/DECK_VAULT_SIGN_UP_TOKEN=$$token/" \
		    .env.production.example > .env.production; \
		chmod 600 .env.production; \
		echo "Created .env.production with a new SECRET_KEY_BASE"; \
		echo "Sign-up token (needed to create your account): $$token"; \
	fi

prod-up:
	$(PROD_COMPOSE) up -d --build

prod-down:
	$(PROD_COMPOSE) down

prod-logs:
	$(PROD_COMPOSE) logs -f

prod-backup:
	@mkdir -p backups && chmod 700 backups
	@stamp=$$(date +%Y%m%d-%H%M%S); \
	$(PROD_COMPOSE) exec -T vault sqlite3 storage/production.sqlite3 ".backup /tmp/deck-vault-backup.sqlite3" && \
	$(PROD_COMPOSE) cp vault:/tmp/deck-vault-backup.sqlite3 backups/deck-vault-$$stamp.sqlite3 && \
	chmod 600 backups/deck-vault-$$stamp.sqlite3 && \
	echo "Saved backups/deck-vault-$$stamp.sqlite3"

# Replaces the contents of the production database with FILE.
prod-restore:
	@test -n "$(FILE)" || { echo "Usage: make prod-restore FILE=path/to/database.sqlite3"; exit 1; }
	@test -f "$(FILE)" || { echo "No such file: $(FILE)"; exit 1; }
	@printf "This replaces the production database with $(FILE). Type yes to continue: "; \
	read answer; test "$$answer" = "yes" || { echo "Cancelled"; exit 1; }
	$(PROD_COMPOSE) stop vault sidekiq
	$(PROD_COMPOSE) run --rm -T --no-deps -v "$(abspath $(FILE)):/import.sqlite3:ro" vault \
		sh -c 'cp /import.sqlite3 /tmp/import.sqlite3 && sqlite3 storage/production.sqlite3 ".restore /tmp/import.sqlite3"'
	$(PROD_COMPOSE) up -d

# ── Setup ────────────────────────────────────────────────────
install:
	cd vault && bundle install
	cd showcase && npm ci

# ── All ──────────────────────────────────────────────────────
test: vault-test vault-cucumber

lint: vault-lint

# ── Menu ─────────────────────────────────────────────────────
menu:
	@printf "\n"
	@printf "$(BOLD)$(CYAN)╔══════════════════════════════════════════════════════════════╗$(RESET)\n"
	@printf "$(BOLD)$(CYAN)║                  Deck Vault - Command Menu                   ║$(RESET)\n"
	@printf "$(BOLD)$(CYAN)╚══════════════════════════════════════════════════════════════╝$(RESET)\n"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)=== Development ===$(RESET)\n"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "1" "make vault-redis" "Start Redis for development (Docker)"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "2" "make vault-server" "Start Rails, the CSS watcher and Sidekiq"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "3" "make vault-console" "Open the Rails console"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "4" "make vault-db-migrate" "Run database migrations"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "5" "make showcase-dev" "Start the showcase dev server"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "6" "make showcase-import" "Import collection data into the showcase"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)=== Testing ===$(RESET)\n"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "7" "make test" "Run all tests (RSpec + Cucumber)"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "8" "make vault-test" "Run RSpec tests"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "9" "make vault-cucumber" "Run Cucumber features"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "10" "make lint" "Run RuboCop with auto-fix"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)=== Build & Deploy ===$(RESET)\n"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "11" "make showcase-build" "Build the showcase static site"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "12" "make showcase-preview" "Preview the showcase build"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "13" "make prod-up" "Build and start the production stack"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "14" "make prod-down" "Stop the production stack (data is kept)"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "15" "make prod-logs" "Follow production logs"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "16" "make prod-backup" "Copy the production database to backups/"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)=== Setup ===$(RESET)\n"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "17" "make install" "Install vault gems and showcase packages"
	@printf "  $(YELLOW)%2s)$(RESET)  %-28s $(DIM)%s$(RESET)\n" "18" "make prod-setup" "Create .env.production with new secrets"
	@printf "\n"
	@read -p "  Enter choice: " choice; \
	case $$choice in \
		1) $(MAKE) vault-redis ;; \
		2) $(MAKE) vault-server ;; \
		3) $(MAKE) vault-console ;; \
		4) $(MAKE) vault-db-migrate ;; \
		5) $(MAKE) showcase-dev ;; \
		6) $(MAKE) showcase-import ;; \
		7) $(MAKE) test ;; \
		8) $(MAKE) vault-test ;; \
		9) $(MAKE) vault-cucumber ;; \
		10) $(MAKE) lint ;; \
		11) $(MAKE) showcase-build ;; \
		12) $(MAKE) showcase-preview ;; \
		13) $(MAKE) prod-up ;; \
		14) $(MAKE) prod-down ;; \
		15) $(MAKE) prod-logs ;; \
		16) $(MAKE) prod-backup ;; \
		17) $(MAKE) install ;; \
		18) $(MAKE) prod-setup ;; \
		*) echo "Invalid choice" ;; \
	esac

help:
	@printf "\n"
	@printf "$(BOLD)Available commands:$(RESET)\n"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)Development$(RESET)\n"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-redis" "Start Redis for development (Docker)"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-server" "Start Rails, the CSS watcher and Sidekiq"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-console" "Open the Rails console"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-db-migrate" "Run database migrations"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make showcase-dev" "Start the showcase dev server"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make showcase-import" "Import collection data into the showcase"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-routes" "Show Rails routes"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)Testing$(RESET)\n"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make test" "Run all tests (RSpec + Cucumber)"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-test" "Run RSpec tests"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-cucumber" "Run Cucumber features"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make lint" "Run RuboCop with auto-fix"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make vault-lint" "Run RuboCop with auto-fix"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)Build & Deploy$(RESET)\n"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make showcase-build" "Build the showcase static site"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make showcase-preview" "Preview the showcase build"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make prod-up" "Build and start the production stack"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make prod-down" "Stop the production stack (data is kept)"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make prod-logs" "Follow production logs"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make prod-backup" "Copy the production database to backups/"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make prod-restore FILE=<path>" "Replace the production database with FILE"
	@printf "\n"
	@printf "  $(BOLD)$(GREEN)Setup$(RESET)\n"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make install" "Install vault gems and showcase packages"
	@printf "  $(CYAN)%-34s$(RESET) %s\n" "make prod-setup" "Create .env.production with new secrets"
	@printf "\n"

list: help

.PHONY: menu help list test lint install \
	vault-server vault-redis vault-console vault-test vault-cucumber \
	vault-lint vault-db-migrate vault-routes \
	showcase-dev showcase-build showcase-preview showcase-import \
	prod-setup prod-up prod-down prod-logs prod-backup prod-restore
