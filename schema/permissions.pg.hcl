// ---------------------------------------------------------------------------
// Database Security as Code  (Atlas v1.1+)
//
// Defines roles, users, and permissions using Atlas HCL.
// This file is blended with the SQLAlchemy-generated schema via
// composite_schema in atlas.hcl.
//
// Reference: https://atlasgo.io/blog/2026/02/03/atlas-v1-1#database-security-as-code
// ---------------------------------------------------------------------------

// ---------- Roles -----------------------------------------------------------

role "app_readonly" {
  comment = "Read-only access for reporting and analytics"
}

role "app_readwrite" {
  comment = "Read-write access for the application service"
}

role "app_admin" {
  superuser   = false
  create_db   = false
  create_role = false
  login       = true
  member_of   = [role.app_readwrite]
  comment     = "Admin role with read-write membership"
}

// ---------- Users -----------------------------------------------------------

user "app_service" {
  password  = var.app_password
  member_of = [role.app_readwrite]
  comment   = "Service account for the application backend"
}

user "app_analyst" {
  password  = var.app_password
  member_of = [role.app_readonly]
  comment   = "Analyst account with read-only access"
}

// ---------- Permissions -----------------------------------------------------

// Read-only role: SELECT on all domain tables
permission {
  for_each   = [table.document, table.section, table.document_section, table.entity]
  for        = each.value
  to         = role.app_readonly
  privileges = [SELECT]
}

// Read-write role: full DML on all domain tables
permission {
  for_each   = [table.document, table.section, table.document_section, table.entity]
  for        = each.value
  to         = role.app_readwrite
  privileges = [SELECT, INSERT, UPDATE, DELETE]
}

// Admin: schema-level ALL so it can manage future objects too
permission {
  for        = schema.public
  to         = role.app_admin
  privileges = [ALL]
  grantable  = true
}

// ---------- Seed / lookup data (Atlas v1.1 declarative data) ----------------
// Example: pre-populate well-known entity types so the app can FK to them
// or validate against a known list.  (Using the `data` block from v1.1.)

// NOTE: If you don't have Atlas Pro or don't want seed data yet, you can
// safely comment out or remove this block.

// data {
//   table = table.entity
//   rows = [
//     { id = 1, section_id = 1, name = "Example Corp", entity_type = "ORG",
//       start_offset = 0, end_offset = 11, confidence = 0.95 },
//   ]
// }
