.DEFAULT_GOAL := menu

# ── Vault (Rails) ────────────────────────────────────────────
vault-server:
	cd vault && bin/dev

vault-server-full:
	cd vault && bin/dev --full

vault-console:
	cd vault && bundle exec rails console

vault-test:
	cd vault && bundle exec rspec

vault-cucumber:
	cd vault && bundle exec cucumber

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

# ── All ──────────────────────────────────────────────────────
test: vault-test vault-cucumber

lint: vault-lint

# ── Menu ─────────────────────────────────────────────────────
menu:
	@echo "╔═══════════════════════════════════════════════════╗"
	@echo "║          Deck Vault — Command Menu                ║"
	@echo "╚═══════════════════════════════════════════════════╝"
	@echo ""
	@echo "  === Vault (Rails) ==="
	@echo "  1) Start vault server          (bin/dev)"
	@echo "  2) Start vault full stack      (bin/dev --full)"
	@echo "  3) Rails console"
	@echo "  4) Run RSpec tests"
	@echo "  5) Run Cucumber features"
	@echo "  6) Run RuboCop linter"
	@echo "  7) Run database migrations"
	@echo ""
	@echo "  === Showcase (Astro) ==="
	@echo "  8) Start showcase dev server"
	@echo "  9) Build showcase"
	@echo "  10) Preview showcase build"
	@echo "  11) Import collection data"
	@echo ""
	@echo "  === All ==="
	@echo "  12) Run all tests (RSpec + Cucumber)"
	@echo ""
	@echo "  === Production (Docker) ==="
	@echo "  13) make prod-setup            Create .env.production"
	@echo "  14) make prod-up               Build and start the production stack"
	@echo "  15) make prod-down             Stop the production stack"
	@echo "  16) make prod-logs             Follow production logs"
	@echo "  17) make prod-backup           Back up the production database"
	@echo ""
	@read -p "Enter choice: " choice; \
	case $$choice in \
		1) $(MAKE) vault-server ;; \
		2) $(MAKE) vault-server-full ;; \
		3) $(MAKE) vault-console ;; \
		4) $(MAKE) vault-test ;; \
		5) $(MAKE) vault-cucumber ;; \
		6) $(MAKE) vault-lint ;; \
		7) $(MAKE) vault-db-migrate ;; \
		8) $(MAKE) showcase-dev ;; \
		9) $(MAKE) showcase-build ;; \
		10) $(MAKE) showcase-preview ;; \
		11) $(MAKE) showcase-import ;; \
		12) $(MAKE) test ;; \
		13) $(MAKE) prod-setup ;; \
		14) $(MAKE) prod-up ;; \
		15) $(MAKE) prod-down ;; \
		16) $(MAKE) prod-logs ;; \
		17) $(MAKE) prod-backup ;; \
		*) echo "Invalid choice" ;; \
	esac

help:
	@echo "Available commands:"
	@echo ""
	@echo "  Vault (Rails):"
	@echo "    make vault-server       Start dev server (Rails + CSS)"
	@echo "    make vault-server-full  Start full stack (Rails + CSS + Sidekiq + Redis)"
	@echo "    make vault-console      Open Rails console"
	@echo "    make vault-test         Run RSpec tests"
	@echo "    make vault-cucumber     Run Cucumber features"
	@echo "    make vault-lint         Run RuboCop with auto-fix"
	@echo "    make vault-db-migrate   Run database migrations"
	@echo "    make vault-routes       Show Rails routes"
	@echo ""
	@echo "  Showcase (Astro):"
	@echo "    make showcase-dev       Start Astro dev server"
	@echo "    make showcase-build     Build static site"
	@echo "    make showcase-preview   Preview production build"
	@echo "    make showcase-import    Import collection data"
	@echo ""
	@echo "  Production (Docker):"
	@echo "    make prod-setup         Create .env.production with a new SECRET_KEY_BASE"
	@echo "    make prod-up            Build and start the production stack"
	@echo "    make prod-down          Stop the production stack (data is kept)"
	@echo "    make prod-logs          Follow production logs"
	@echo "    make prod-backup        Copy the production database to backups/"
	@echo "    make prod-restore FILE= Replace the production database with FILE"
	@echo ""
	@echo "  Combined:"
	@echo "    make test               Run all tests (RSpec + Cucumber)"
	@echo "    make lint               Run all linters"

list: help

.PHONY: menu help list test lint \
	vault-server vault-server-full vault-console vault-test vault-cucumber \
	vault-lint vault-db-migrate vault-routes \
	showcase-dev showcase-build showcase-preview showcase-import \
	prod-setup prod-up prod-down prod-logs prod-backup prod-restore
