# Claude Code Instructions

**Read [`AGENTS.md`](./AGENTS.md) for complete coding guidelines.**

## Critical Reminders

### Database Preservation
The development database contains **real user data** that is irreplaceable.

**NEVER run without explicit user confirmation:**
- `rails db:reset` / `rails db:drop` / `rails db:schema:load`
- `rm vault/storage/*.sqlite3`

**Always suggest backup first:**
```bash
cp vault/storage/development.sqlite3 vault/storage/development.sqlite3.backup
```

### Project Structure
```
deck_vault/
├── vault/          # Rails app (main project)
├── showcase/       # Astro static site
├── seller/         # Node.js app (planned)
└── AGENTS.md       # Detailed coding guidelines
```

### Quick Commands (from vault/)
```bash
# Development
bin/dev                    # Rails + CSS + Sidekiq (requires Redis: docker compose up -d redis)

# Testing
bundle exec rspec          # All RSpec tests
bundle exec cucumber       # Cucumber features
bundle exec rspec spec/requests/  # Request specs only

# Linting
bin/rubocop -A             # Auto-fix
```

From the repo root, `make help` lists every task (`make test`, `make lint`, `make prod-up`, ...).

### Commit Convention
Prefix commits with project: `[vault] Add feature description`
