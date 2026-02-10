# =============================================================================
# Atlas + SQLAlchemy Migration Management
#
# Prerequisites:
#   brew install ariga/tap/atlas   (or: curl -sSf https://atlasgo.sh | sh)
#   uv sync                        (install Python deps)
#   docker                         (for Atlas dev-db and testcontainers)
#
# Default database URL can be overridden:
#   make migrate-apply DB_URL="postgres://user:pass@host:5432/mydb"
# =============================================================================

# ---------- Configuration ----------------------------------------------------

DB_URL       ?= postgres://postgres:postgres@localhost:5432/atlas_test?sslmode=disable
ATLAS_ENV    ?= local
MIGRATIONS   := migrations

.PHONY: help install atlas-install ensure-atlas atlas-free atlas-pro atlas-mode \
        db-start db-stop \
        schema-inspect schema-diff schema-apply \
        migrate-diff migrate-apply migrate-status migrate-lint migrate-hash \
        migrate-down migrate-validate \
        test test-verbose clean

# ---------- Default target ---------------------------------------------------

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'

# ---------- Setup ------------------------------------------------------------

install: ## Install Python dependencies with uv
	uv sync

atlas-install: ## Install the Atlas CLI (Homebrew or curl fallback)
	@if command -v brew >/dev/null 2>&1; then \
		echo "Installing Atlas via Homebrew..."; \
		brew install ariga/tap/atlas; \
	else \
		echo "Homebrew not found, installing Atlas via curl..."; \
		curl -sSf https://atlasgo.sh | sh; \
	fi

ensure-atlas:
	@if ! command -v atlas >/dev/null 2>&1; then \
		printf "Atlas CLI not found. Install it now? [y/N] "; \
		read answer; \
		case "$$answer" in \
			[yY]*) $(MAKE) atlas-install;; \
			*) echo "Aborting. Install Atlas manually and try again."; exit 1;; \
		esac; \
	fi

atlas-free: ## Switch atlas.hcl to free mode (tables only)
	@./scripts/toggle-atlas-mode.sh free

atlas-pro: ## Switch atlas.hcl to pro mode (tables + roles/permissions)
	@./scripts/toggle-atlas-mode.sh pro

atlas-mode: ## Show current atlas.hcl mode (free or pro)
	@./scripts/toggle-atlas-mode.sh show

# ---------- Local Postgres (Docker) ------------------------------------------

db-start: ## Start a local PostgreSQL 16 container
	@docker run -d --name atlas_test_pg \
		-e POSTGRES_USER=postgres \
		-e POSTGRES_PASSWORD=postgres \
		-e POSTGRES_DB=atlas_test \
		-p 5432:5432 \
		postgres:16 || true
	@echo "Waiting for Postgres to be ready..."
	@until docker exec atlas_test_pg pg_isready -U postgres > /dev/null 2>&1; do sleep 0.5; done
	@echo "Postgres is ready on localhost:5432"

db-stop: ## Stop and remove the local PostgreSQL container
	docker rm -f atlas_test_pg 2>/dev/null || true

db-psql: ## Open a psql shell to the local database
	docker exec -it atlas_test_pg psql -U postgres -d atlas_test

# ---------- Schema inspection (declarative) ----------------------------------

schema-inspect: ensure-atlas ## Inspect the current live database schema
	atlas schema inspect --env $(ATLAS_ENV) --url "$(DB_URL)"

schema-diff: ensure-atlas ## Show diff between desired state and live database
	atlas schema diff --env $(ATLAS_ENV) --to "$(DB_URL)"

schema-apply: ensure-atlas ## Apply desired schema to live database (declarative)
	atlas schema apply --env $(ATLAS_ENV) --url "$(DB_URL)"

schema-apply-auto: ensure-atlas ## Apply desired schema non-interactively
	atlas schema apply --env $(ATLAS_ENV) --url "$(DB_URL)" --auto-approve

# ---------- Versioned migrations ---------------------------------------------

migrate-diff: ensure-atlas ## Generate a new migration from model changes
	atlas migrate diff --env $(ATLAS_ENV)

migrate-apply: ensure-atlas ## Apply pending migrations to the database
	atlas migrate apply --env $(ATLAS_ENV) --url "$(DB_URL)"

migrate-status: ensure-atlas ## Show migration status for the database
	atlas migrate status --env $(ATLAS_ENV) --url "$(DB_URL)"

migrate-lint: ensure-atlas ## Lint migration files for issues
	atlas migrate lint --env $(ATLAS_ENV) --latest 1

migrate-validate: ensure-atlas ## Validate migration directory integrity
	atlas migrate validate --env $(ATLAS_ENV)

migrate-hash: ensure-atlas ## Recalculate the migration directory hash
	atlas migrate hash --env $(ATLAS_ENV)

migrate-down: ensure-atlas ## Roll back the last applied migration
	atlas migrate down --env $(ATLAS_ENV) --url "$(DB_URL)"

# ---------- DDL preview (via provider) ---------------------------------------

ddl-preview: ## Print the DDL that atlas-provider-sqlalchemy generates
	uv run python load_models.py

# ---------- Testing ----------------------------------------------------------

test: ## Run tests with testcontainers (needs Docker)
	uv run pytest tests/ -x -q

test-verbose: ## Run tests with verbose output
	uv run pytest tests/ -x -v --tb=short

# ---------- Housekeeping -----------------------------------------------------

clean: ## Remove generated artifacts
	rm -rf $(MIGRATIONS)/*.sql $(MIGRATIONS)/atlas.sum
	find . -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true
	find . -name '*.pyc' -delete 2>/dev/null || true
