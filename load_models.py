"""Load SQLAlchemy models and print DDL for Atlas provider (script mode)."""

from app.models import Base, Document, DocumentSection, Entity, Section
from atlas_provider_sqlalchemy.ddl import print_ddl

# Ensure all models are imported so they register with Base.metadata
_ = (Document, Section, DocumentSection, Entity)

print_ddl("postgresql", [Document, Section, DocumentSection, Entity])
