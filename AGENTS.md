# Agent Coding Guidelines - Deck Vault Monorepo

This document provides essential guidelines for agentic coding in the Deck Vault monorepo.

## Repository Structure

```
deck_vault/
├── vault/         # Rails app for collection management
├── showcase/      # Static site generator (Astro)
├── seller/        # Cardmarket seller app (Node.js)
├── docker-compose.yml       # Development stack only
├── docker-compose.prod.yml  # Production stack (see DEPLOY.md)
├── .env.production.example
├── DEPLOY.md
├── README.md
└── AGENTS.md
```

---

## CRITICAL: Database Preservation

**The development database contains the user's real card collection data. This data is irreplaceable and must be protected at all costs.**

### Database Files (DO NOT DELETE OR OVERWRITE)
- `vault/storage/development.sqlite3` - Production collection data
- `vault/storage/test.sqlite3` - Test database (safe to reset)
- `vault/storage/card_images/` - Downloaded card images

### Dangerous Operations - ALWAYS WARN USER FIRST
Before running any of these commands, **explicitly warn the user** and ask for confirmation:

| Command | Risk | Warning Required |
|---------|------|------------------|
| `rails db:reset` | **DESTROYS ALL DATA** | Always |
| `rails db:drop` | **DESTROYS ALL DATA** | Always |
| `rails db:schema:load` | **DESTROYS ALL DATA** | Always |
| `rails db:migrate:reset` | **DESTROYS ALL DATA** | Always |
| `rm vault/storage/*.sqlite3` | **DESTROYS ALL DATA** | Always |
| `git clean -fd` | May delete database | Check flags |
| `rails db:seed` | May overwrite data | If seeds modify existing records |

### Safe Operations
These commands are safe and preserve existing data:
- `rails db:migrate` - Adds new columns/tables, preserves data
- `rails db:rollback` - Reverses last migration (usually safe)
- `bundle exec rspec` - Uses separate test database
- `bundle exec cucumber` - Uses separate test database

The built stylesheet is not in git. On a fresh clone run `bin/setup --skip-server` (or `bin/rails tailwindcss:build`) once before running tests directly; `make vault-test` and `make vault-cucumber` build it for you.

### Before Any Destructive Database Operation
1. **STOP** and warn the user about potential data loss
2. Ask if they have a backup (they can export via UI or copy the .sqlite3 file)
3. Suggest creating a backup: `cp vault/storage/development.sqlite3 vault/storage/development.sqlite3.backup`
4. Only proceed with explicit user confirmation

### Card Images
The `vault/storage/card_images/` directory contains downloaded card images. While these can be re-downloaded from Scryfall, it's time-consuming. Avoid deleting unless necessary.

---

## Vault (Rails App)

**Location:** `vault/`

### Development Setup

**Prerequisites:**
- Ruby (version in `vault/.ruby-version`)
- Rails 8.1 (pinned in `vault/Gemfile`)
- SQLite3
- Docker (for Redis)

**Initial Setup:**
```bash
cd vault
bundle install
cp .env.example .env
bin/rails db:create db:migrate
docker-compose -f ../docker-compose.yml up -d redis
```

### Build, Test & Lint Commands

All commands should be run from the `vault/` directory.

#### Running Tests (RSpec)
```bash
# Run all RSpec tests
bundle exec rspec

# Run specific test suites
bundle exec rspec spec/models                    # Model unit tests
bundle exec rspec spec/requests                  # Controller/request tests
bundle exec rspec spec/requests/auth_spec.rb     # Authentication tests only

# Run with detailed output
bundle exec rspec --format documentation

# Run single test file
bundle exec rspec spec/models/user_spec.rb

# Run tests matching a pattern
bundle exec rspec -e "validations"
```

#### Running Tests (Cucumber - BDD Acceptance Tests)
```bash
# Run all Cucumber scenarios
bundle exec cucumber

# Run specific feature file
bundle exec cucumber features/binder_view.feature

# Run specific scenario by line number
bundle exec cucumber features/binder_view.feature:17

# Run with verbose output
bundle exec cucumber --format pretty

# Run only non-WIP scenarios (default)
bundle exec cucumber --tags 'not @wip'

# Run JavaScript scenarios (requires Chrome/Chromium)
bundle exec cucumber --tags @javascript
```

#### Code Quality
```bash
# Lint with RuboCop (Omakase Rails style)
bin/rubocop

# Auto-fix linting issues
bin/rubocop -A

# Security audit for gems
bin/bundler-audit

# Security scan for vulnerabilities
bin/brakeman
```

### Development Workflow

```bash
# Terminal 1: Redis, needed by Sidekiq (from the repo root)
docker compose up -d redis

# Terminal 2: Rails + Tailwind watcher + Sidekiq (from vault/)
bin/dev
```

`bin/dev` starts the processes in `vault/Procfile.dev`. From the repo root, `make vault-redis` and `make vault-server` do the same.

#### Shutdown
```bash
# Stop foreman (Ctrl+C)
# Stop Redis (from repo root)
docker-compose down

# Kill any remaining processes
pkill -f "puma|sidekiq|tailwindcss"
```

### Code Style Guidelines

#### File Organization
- **Models:** `vault/app/models/` - Keep business logic and validations here
- **Controllers:** `vault/app/controllers/` - Handle HTTP requests, keep logic thin. One controller per resource with the standard actions only (`index`, `show`, `create`, `update`, `destroy`): a new operation is a new resource, not a custom action. Resources of one set live under `card_sets/` (for example `CardSets::RefreshesController#create`), whole-collection imports and exports under `collection/`
- **Views:** display values only. Counting, sorting and layout belong in models, including plain Ruby ones such as `CollectionStats`, `BinderLayout` (cover statistics, page progress, page buttons), `CollectionExport`, `CollectionRestore` (backup restore) and `ImageDownloadProgress`. Sort keys for cards are in `Card::Sortable`; change owned quantities through `CollectionCard.add_copies` and `CollectionCard.set_copies`
- **Services:** `vault/app/services/` - The chat, the CSV and Delver imports and previews, the Anthropic model list and the gist export. A new outside API gets a client class instead: see API Integration below
- **Jobs:** `vault/app/jobs/` - Background jobs using Sidekiq
- **Helpers:** `vault/app/helpers/` - View helpers only
- **Tests:** `vault/spec/` - RSpec tests

#### Naming Conventions
- **Constants:** `SCREAMING_SNAKE_CASE` - `PAGE_DELAY`, `DOWNLOAD_TIMEOUT`
- **Classes:** `PascalCase` - `CardSet`, `Scryfall::Client`, `DownloadCardImagesJob`
- **Methods:** `snake_case` - `download_progress_percentage`, `all_images_downloaded?`
- **Variables:** `snake_case` - `@card_set`, `card_data`, `images_count`
- **Booleans:** End with `?` - `is_valid?`, `all_images_downloaded?`
- **Database:** `snake_case` - `download_status`, `images_downloaded`

#### Imports & Dependencies
```ruby
# Standard: require statements at top
require "fileutils"

# Rails conventions: use implicit requires
# HTTParty is auto-required via Gemfile

# Order: constants, includes, then class definition
class MyClass < ApplicationRecord
  CONSTANT = "value".freeze
  
  has_many :cards
  validates :code, presence: true
end
```

#### Type Hints & Comments
- Use inline comments for complex logic: `# Skip if already downloaded`
- Document methods with comment above: `# Fetch all Magic: The Gathering sets`
- No explicit type hints (Ruby is dynamically typed)
- Use descriptive variable names instead: `images_count` not `count`

#### Formatting
- **Frozen strings:** every Ruby file under `app/`, `lib/` and `config/initializers/` starts with `# frozen_string_literal: true` (RuboCop enforces it; `bin/rubocop -A` adds it)
- **Indentation:** 2 spaces (never tabs)
- **Line length:** Prefer <100 chars, max 120
- **Arrays/Hashes:** Use bracket notation for single-line, proper formatting for multi-line:
  ```ruby
  # Single line
  validates :code, :name, presence: true
  
  # Multi-line
  enum :download_status, {
    pending: "pending",
    downloading: "downloading",
    completed: "completed",
    failed: "failed"
  }
  ```

#### Error Handling
```ruby
# Rescue the errors you expect, by name. For calls to an outside service
# that is NetworkErrors::ALL
rescue *NetworkErrors::ALL => e
  Rails.logger.error("Error message: #{e.message}")
  []  # Return sensible default

# rescue StandardError only to log and re-raise, or at an outer boundary such
# as a job or a controller action. Never rescue Exception. A broad rescue
# around app code hides bugs as "the service failed"

# Use raise only for re-raising or critical errors
raise if e.critical?

# Specific exception classes for API errors
rescue ActiveRecord::RecordNotFound
  render json: { errors: "Not found" }, status: :not_found
```

#### Database
- Use `has_many`, `belongs_to` associations
- Always add `dependent: :destroy` for cleanup: `has_many :cards, dependent: :destroy`
- Use `validates` for data integrity:
  ```ruby
  validates :code, :name, presence: true
  validates :code, uniqueness: true
  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_COPIES }
  ```
- Set codes are stored in lower case: `CardSet` normalizes `code` and `parent_set_code`, so `CardSet.find_by(code: "DOM")` finds `dom`. Normalize a code from a request with `CardSet.normalize_value_for(:code, value)` before using it outside a query
- Back every `uniqueness` validation with a unique index: the validation alone lets two simultaneous requests both save
- Use enums for status fields: `enum :download_status, { pending: "pending", ... }`

#### API Integration
- Give each outside API a client class under `vault/app/models/` that only makes requests and returns the answer: `Scryfall::Client`. Read the answer in its own class (`Scryfall::CardData`, `Scryfall::Catalog`) and put what the app does with it on the model it changes (`CardSet.import_from_scryfall`, `Card#refresh_image_uris`)
- Rescue request errors by name and log them: `rescue *NetworkErrors::ALL => e`
- A client returns nil or an empty list when the API refuses a request, and lets network errors rise. The model method that called it rescues them and returns a sensible default

#### Controllers
- Keep thin: delegate to services/models
- Use `before_action` for setup: `before_action :set_card_set, only: [:show]`
- Private helper methods at bottom: `private` separator
- JSON responses use consistent format:
  ```ruby
  render json: { success: true, data: object }
  render json: { errors: errors }, status: :unprocessable_entity
  ```

#### Views
- Style with Tailwind utility classes. The app's own CSS lives in `vault/app/assets/tailwind/`: `application.css` imports `fonts` (the `@font-face` rules) and then, into the `components` layer, `base`, `layout`, `bookplate`, `card_sets_index`, `chat`, `card_set` and `binder` (later files override earlier ones), so a utility class overrides them
- Two typefaces, served from `vault/app/assets/fonts/` (never from another site): Alegreya Sans for everything, and Cormorant Garamond for `h1` to `h3` and anything with the class `font-display`. A new weight or style needs its `.woff2` files and an `@font-face` rule in `app/assets/tailwind/fonts.css`
- Use the named colours from the `@theme` block in `application.css`: the brown scale `umber-950` (darkest) to `umber-50`, `accent` and `accent-bright`, `moss` (complete, saved), `wax` (owned copies, deleting, errors), and `parchment` with `ink` and `ink-soft` for a page laid on the leather and the text on it. Write `bg-umber-800`, not `bg-[#3a2418]`; in a stylesheet write `var(--color-umber-800)`. Text on an `accent` background is `umber-950`. A script that sets a colour writes `var(--color-moss-300)`, never a hex value
- Use an inline `style` only for a value computed from data (a colour, a width), and for `display:none` on a panel that JavaScript opens (the controllers read `element.style.display`)
- No `<style>` elements in views, except the mailer layout
- Escape every outside value that JavaScript writes into HTML (`escapeHtml` in `set_filter_controller.js`)
- Use data attributes for JavaScript: `data-card-id="<%= card.id %>"`
- No `on...` attributes and no `<script>` elements in views: behaviour goes in a Stimulus controller in `vault/app/javascript/controllers/`, registered in `application.js`. Hover and state colours are classes (`hover:bg-umber-700`, `data-[showing=back]:bg-accent`), not script
- Read a card's stored image addresses with `Card#front_image_uris` and `Card#back_face_image_uris`, never `JSON.parse` on the column
- Prefer conditional operators: `@status == 'active' ? 'green' : 'red'`
- Auto-escape variables (Rails default is safe)

#### Background Jobs (Sidekiq)
- Use `queue_as :default` for most jobs
- Add retries: `sidekiq_options retry: 3`
- Log success and failures: `Rails.logger.info/warn/error`
- Always rescue and re-raise: `rescue StandardError => e; raise`
- Update progress in database if needed

#### Testing with RSpec
- Test file mirrors source: `app/models/card.rb` → `spec/models/card_spec.rb`
- Use FactoryBot factories for test data: `create(:card), build(:user)`
- Use shoulda-matchers for model testing: `validate_presence_of(:username)`
- Descriptive test names: `'returns 0 when card_count is zero'`
- Happy path, sad path, and edge case coverage
- Request tests should login users: create user and POST to login route first
- Use `before do` for common setup in request tests

#### Gems & Dependencies
- Gem versions are pinned exactly in `vault/Gemfile` (e.g. `gem "rails", "8.1.4.1"`); update the pin and `Gemfile.lock` together
- Group gems by environment: `group :development, :test do`
- Use `bundle update` sparingly, prefer `bundle install`
- Check compatibility before upgrading: Sidekiq 8 needs `connection_pool` 3.x (pinned `3.0.3`)

### Project-Specific Patterns

#### Authentication
- Uses custom bcrypt authentication (no Devise needed)
- `ApplicationController#authenticate_user` protects all routes by default
- `SessionsController` handles login/logout
- `RegistrationsController` handles signup
- Routes: GET/POST `/login`, GET/POST `/sign_up`, DELETE `/logout`
- User model: `has_secure_password`, username validation
- Session stored in encrypted Rails cookie, tied to the user's `session_token`; logout replaces the token, which ends every session of the user
- `LoginThrottle` limits login attempts per client address (5 attempts, then a 15-minute lockout; Redis in production, memory otherwise)
- Sign-up is open for the first account only, unless `ALLOW_SIGN_UP=true`; the form asks for `DECK_VAULT_SIGN_UP_TOKEN` when it is set
- Action Cable connections require a logged-in session (`ApplicationCable::Connection`)
- Test helper: Login users in request specs with `post login_path, params: { username:, password: }`

#### Chat Feature (Claude AI)
The app includes an AI chat assistant powered by Claude for natural language collection queries.

**Location:** `vault/app/services/chat_service.rb`, `vault/app/controllers/chat_controller.rb`

**Setup:**
```bash
# Add to .env
ANTHROPIC_API_KEY=sk-ant-...
```
The key can also be saved on the Settings page, which is checked before the env var. The service uses the official `anthropic` gem (`Anthropic::Client`).

The model comes from the Settings page or the `CHAT_MODEL` env var; the default is `claude-opus-5-5`. The list of models comes from the Anthropic API, with `FALLBACK_MODELS` in `AnthropicModelsService` used when it cannot be fetched.

**Routes:** `GET /chat`, `POST /chat`

**ChatService Tools:**
- `get_collection_stats` - Collection statistics
- `list_sets` - List downloaded sets  
- `get_set_cards` - Cards in a specific set
- `search_cards` - Search by name/set
- `get_owned_cards` - Cards you own
- `get_missing_cards` - Cards you don't own
- `update_card_quantity` - Update quantities

**Testing:**
```bash
bundle exec rspec spec/requests/chat_spec.rb
bundle exec rspec spec/services/chat_service_spec.rb
```

#### API v1 Endpoints
RESTful JSON API for programmatic access.

**Authentication:** every request needs `Authorization: Bearer <token>`, where the token is the value of the `DECK_VAULT_API_TOKEN` environment variable. If the variable is not set, the API rejects all requests with 401.

**Location:** `vault/app/controllers/api/v1/`

**Endpoints:**
```
GET  /api/v1/stats              # Collection statistics
GET  /api/v1/sets               # List completed sets
GET  /api/v1/sets/:code         # Set details with cards
POST /api/v1/sets/download      # Download new set from Scryfall
GET  /api/v1/cards              # Search/filter cards
GET  /api/v1/cards/:id          # Card details
PATCH /api/v1/cards/:id         # Update card quantity
```

**Query Parameters for `/api/v1/cards`:**
- `q` - Search by card name
- `set` - Filter by set code
- `rarity` - Filter by rarity (common, uncommon, rare, mythic)
- `owned=true` - Only owned cards
- `missing=true` - Only missing cards
- `limit` - Max results (default 100, max 500)

**Testing:**
```bash
bundle exec rspec spec/requests/api/v1/
```

#### Delver Lens Import
Import collections from Delver Lens CSV exports.

**Location:** `vault/app/services/delver_csv_import_service.rb`

**Features:**
- Parses Delver Lens CSV format (Name, Set code, Foil, Quantity, Scryfall ID)
- Auto-downloads missing sets from Scryfall
- Two modes: "add" (merge quantities) or "replace" (clear and import)
- Handles foil cards correctly

**Routes:** `POST /collection/delver_csv_preview`, `POST /collection/delver_csv_import`

**Testing:**
```bash
bundle exec cucumber features/delver_import.feature
```

#### Scryfall Integration
- Make every call to the Scryfall API through `Scryfall::Client`, which sends the headers Scryfall requires, pauses between pages and follows the `has_more` flag. Image files are the one exception: `Card::ImageFile` fetches them from Scryfall's image servers
- Download or refresh a set with `CardSet.import_from_scryfall(code)` and `card_set.refresh_from_scryfall`; list what Scryfall offers with `Scryfall::Catalog`
- A card downloads its own images: `card.download_image`, `card.download_back_image` (files are handled by `Card::ImageFile`)
- Download images asynchronously: queue `DownloadCardImagesJob`
- Skip images that are already on disk

#### Background Jobs
- Queue from the model or the controller: `DownloadCardImagesJob.perform_later(card_id)`
- Never call Scryfall once per card inside a request. To retry images long after a set was downloaded, queue with `refresh_addresses: true`; the job then asks Scryfall for the card's current image addresses first
- Progress tracking: update `card_set.images_downloaded` and `download_status`; the set page reads its figures from `ImageDownloadProgress`
- Ensure idempotence: check `image_path.present?` before downloading

#### Database Queries
- Use `includes` to prevent N+1: `@cards.includes(:collection_card)`
- Use `where.not` for negation: `cards.where.not(image_path: nil)`
- Count efficiently: `CardSet.count` not loading all

#### MCP Server (Model Context Protocol)
The vault app includes a built-in MCP server for LLM integration (Claude Desktop, etc.).

**Location:** `vault/app/mcp/tools/`

**Running the MCP Server:**
```bash
cd vault
bin/mcp_server
```

**Claude Desktop Configuration:**
Add to your Claude Desktop config (`~/.config/claude/claude_desktop_config.json`):
```json
{
  "mcpServers": {
    "deck-vault": {
      "command": "/path/to/vault/bin/mcp_server",
      "args": []
    }
  }
}
```

**Available Tools:**
- `get_collection_stats` - Get collection statistics
- `list_sets` - List all downloaded sets
- `get_set_details` - Get cards in a specific set
- `search_cards` - Search cards by name/set/rarity
- `get_owned_cards` - Get cards you own
- `get_missing_cards` - Get cards you don't own
- `update_card_quantity` - Update card quantities

**Creating New Tools:**
```ruby
# app/mcp/tools/my_tool.rb
module Mcp
  module Tools
    class MyTool < MCP::Tool
      tool_name "my_tool"
      description "Description of what the tool does"

      input_schema(
        properties: {
          param_name: { type: "string", description: "Param description" }
        },
        required: ["param_name"]
      )

      class << self
        def call(param_name:, server_context:)
          # Tool implementation using Rails models
          result = { data: "result" }
          MCP::Tool::Response.new([{
            type: "text",
            text: JSON.pretty_generate(result)
          }])
        end
      end
    end
  end
end
```

---

## Showcase (Astro Static Site)

**Location:** `showcase/`
**Status:** Active (dashboard, set browser, per-set grid and binder views)

### Tech Stack
- Astro
- TypeScript
- Tailwind CSS

### Commands
```bash
cd showcase
npm install
npm run import -- --input ../collection.json  # Import collection data and images
npm run dev        # Development server
npm run build      # Build static site
npm run preview    # Preview built site
```

See [showcase/README.md](showcase/README.md) for details.

---

## Seller (Node.js App)

**Location:** `seller/`
**Status:** Planned

### Tech Stack
- Node.js + Express
- TypeScript
- SQLite
- Cardmarket API

### Commands (planned)
```bash
cd seller
npm install
npm run dev        # Development server
npm run build      # Build for production
```

---

## Git & Commits

- Write clear commit messages: "Add feature" or "Fix bug: description"
- Reference related code: include file paths in messages
- One logical change per commit
- Never force push without explicit request
- Prefix commits with project when relevant: `[vault] Add export endpoint`

## Debugging

### Vault
- Use Rails logger: `Rails.logger.info("message")`
- Check development log: `tail -f vault/log/development.log`
- Use `rails console` for debugging (from vault/)
- Check Redis: `docker-compose exec redis redis-cli`
- Monitor Sidekiq: `bundle exec sidekiq -v` shows connected/processing

## Documentation

- Update root README.md for monorepo-level changes
- Update vault/README.md for vault-specific changes
- Update vault/SIDEKIQ_SETUP.md for infrastructure changes
- Add inline comments for non-obvious logic
- Keep AGENTS.md current with code changes
