// ---------------------------------------------------------------------------
// Atlas project configuration
//
// Uses SQLAlchemy models as the schema source. With Atlas Pro enabled,
// a composite schema blends models with HCL-defined roles & permissions.
//
// Toggle between free and pro mode:
//   make atlas-free    # tables only (default)
//   make atlas-pro     # tables + roles/permissions (requires atlas login)
//   make atlas-mode    # show current mode
//
// Requires: atlas-provider-sqlalchemy (pip install atlas-provider-sqlalchemy)
// ---------------------------------------------------------------------------

// ---------- variables -------------------------------------------------------

variable "db_url" {
  type    = string
  default = "postgres://postgres:postgres@localhost:5432/atlas_test?sslmode=disable"
}

variable "app_password" {
  type    = string
  default = "changeme"
}

// ---------- load SQLAlchemy models ------------------------------------------

data "external_schema" "sqlalchemy" {
  program = [
    "uv", "run", "python", "load_models.py"
  ]
}

// ---------- composite schema: models + HCL security -------------------------
// Requires Atlas Pro. Merges SQLAlchemy tables with schema/permissions.pg.hcl.

// @pro-begin
// data "composite_schema" "app" {
  // schema "public" {
    // url = data.external_schema.sqlalchemy.url
  // }
  // schema "public" {
    // url = "file://schema/permissions.pg.hcl"
  // }
// }
// @pro-end

// ---------- environments ----------------------------------------------------

env "local" {
  // @free-begin
  src = data.external_schema.sqlalchemy.url
  // @free-end
  // @pro-begin
  // schema {
    // src = data.composite_schema.app.url
    // mode {
      // roles       = true
      // permissions = true
    // }
  // }
  // @pro-end
  url = var.db_url
  dev = "docker://postgres/16/dev?search_path=public"

  migration {
    dir = "file://migrations"
  }

  format {
    migrate {
      diff = "{{ sql . \"  \" }}"
    }
  }
}

// Versioned workflow environment (same sources, explicit migration dir)
env "versioned" {
  // @free-begin
  src = data.external_schema.sqlalchemy.url
  // @free-end
  // @pro-begin
  // schema {
    // src = data.composite_schema.app.url
    // mode {
      // roles       = true
      // permissions = true
    // }
  // }
  // @pro-end
  url = var.db_url
  dev = "docker://postgres/16/dev?search_path=public"

  migration {
    dir = "file://migrations"
  }

  format {
    migrate {
      diff = "{{ sql . \"  \" }}"
    }
  }
}
