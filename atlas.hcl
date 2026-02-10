// ---------------------------------------------------------------------------
// Atlas project configuration
//
// Uses a composite schema that blends:
//   1. SQLAlchemy models  (tables / indexes / FKs)
//   2. Hand-written HCL   (roles, permissions, seed data)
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
//
// To enable Database Security as Code (Atlas Pro), uncomment the second
// schema "public" block below so that roles, users, and permissions from
// schema/permissions.pg.hcl are merged into the desired state. Then switch
// both environments from `src` to the `schema { ... }` block shown in the
// commented-out sections.

data "composite_schema" "app" {
  // First layer: the SQLAlchemy ORM tables
  schema "public" {
    url = data.external_schema.sqlalchemy.url
  }
  // Second layer: hand-written HCL (roles, permissions, seed data)
  // Requires Atlas Pro -- uncomment to enable:
  // schema "public" {
  //   url = "file://schema/permissions.pg.hcl"
  // }
}

// ---------- environments ----------------------------------------------------

env "local" {
  src = data.composite_schema.app.url
  url = var.db_url
  dev = "docker://postgres/16/dev?search_path=public"

  // Database Security as Code (Atlas Pro) -- to enable roles & permissions,
  // replace the `src` attribute above with this `schema` block:
  //
  // schema {
  //   src = data.composite_schema.app.url
  //   mode {
  //     roles       = true
  //     permissions = true
  //   }
  // }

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
  src = data.composite_schema.app.url
  url = var.db_url
  dev = "docker://postgres/16/dev?search_path=public"

  // Database Security as Code (Atlas Pro) -- to enable roles & permissions,
  // replace the `src` attribute above with this `schema` block:
  //
  // schema {
  //   src = data.composite_schema.app.url
  //   mode {
  //     roles       = true
  //     permissions = true
  //   }
  // }

  migration {
    dir = "file://migrations"
  }

  format {
    migrate {
      diff = "{{ sql . \"  \" }}"
    }
  }
}
