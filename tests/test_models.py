"""Tests that verify the SQLAlchemy models work against a real PostgreSQL instance."""

import subprocess

import sqlalchemy
from sqlalchemy import text

from app.models.document import Document
from app.models.document_section import DocumentSection
from app.models.entity import Entity
from app.models.section import Section


# ---------------------------------------------------------------------------
# Basic CRUD tests using testcontainers
# ---------------------------------------------------------------------------


class TestModelsAgainstPostgres:
    """Verify that the ORM models round-trip through a real Postgres."""

    def test_create_document(self, session):
        doc = Document(title="Test Document", content_type="text/plain")
        session.add(doc)
        session.flush()

        assert doc.id is not None
        assert doc.title == "Test Document"

    def test_create_section(self, session):
        sec = Section(heading="Introduction", body="Lorem ipsum dolor sit amet.")
        session.add(sec)
        session.flush()

        assert sec.id is not None
        assert sec.heading == "Introduction"

    def test_link_document_to_section(self, session):
        doc = Document(title="Linked Doc", content_type="text/html")
        sec = Section(heading="Chapter 1", body="Content here.")
        session.add_all([doc, sec])
        session.flush()

        ds = DocumentSection(document_id=doc.id, section_id=sec.id, position=0)
        session.add(ds)
        session.flush()

        assert ds.document_id == doc.id
        assert ds.section_id == sec.id

    def test_create_entity(self, session):
        sec = Section(heading="People", body="Alice met Bob at Acme Corp.")
        session.add(sec)
        session.flush()

        ent = Entity(
            section_id=sec.id,
            name="Acme Corp",
            entity_type="ORG",
            start_offset=19,
            end_offset=28,
            confidence=0.92,
        )
        session.add(ent)
        session.flush()

        assert ent.id is not None
        assert ent.entity_type == "ORG"

    def test_cascade_delete_document_removes_links(self, session):
        doc = Document(title="Ephemeral", content_type="text/plain")
        sec = Section(heading="Temp", body="Gone soon.")
        session.add_all([doc, sec])
        session.flush()

        ds = DocumentSection(document_id=doc.id, section_id=sec.id, position=0)
        session.add(ds)
        session.flush()

        session.delete(doc)
        session.flush()

        remaining = session.query(DocumentSection).filter_by(document_id=doc.id).all()
        assert remaining == []

    def test_unique_constraint_on_document_position(self, session):
        doc = Document(title="Ordered", content_type="text/plain")
        s1 = Section(heading="A", body="aaa")
        s2 = Section(heading="B", body="bbb")
        session.add_all([doc, s1, s2])
        session.flush()

        ds1 = DocumentSection(document_id=doc.id, section_id=s1.id, position=0)
        ds2 = DocumentSection(document_id=doc.id, section_id=s2.id, position=0)
        session.add_all([ds1, ds2])

        with sqlalchemy.exc.IntegrityError:
            try:
                session.flush()
            except sqlalchemy.exc.IntegrityError:
                session.rollback()
                raise


# ---------------------------------------------------------------------------
# Test that atlas-provider-sqlalchemy can load the models
# ---------------------------------------------------------------------------


class TestAtlasProvider:
    """Verify the atlas-provider-sqlalchemy script produces valid DDL."""

    def test_load_models_script_runs(self):
        """Run load_models.py and check it produces SQL DDL output."""
        result = subprocess.run(
            ["uv", "run", "python", "load_models.py"],
            capture_output=True,
            text=True,
        )
        assert result.returncode == 0, f"Script failed: {result.stderr}"
        output = result.stdout
        assert "CREATE TABLE" in output.upper(), (
            f"Expected CREATE TABLE in output, got:\n{output}"
        )
        # Check all four tables appear
        for table in ["document", "section", "document_section", "entity"]:
            assert table in output.lower(), f"Table {table!r} missing from DDL output"


# ---------------------------------------------------------------------------
# Schema verification against running DB
# ---------------------------------------------------------------------------


class TestSchemaIntegrity:
    """Verify the schema structure in the running PostgreSQL container."""

    def test_all_tables_exist(self, engine):
        inspector = sqlalchemy.inspect(engine)
        tables = set(inspector.get_table_names())
        expected = {"document", "section", "document_section", "entity"}
        assert expected.issubset(tables), f"Missing tables: {expected - tables}"

    def test_foreign_keys_on_document_section(self, engine):
        inspector = sqlalchemy.inspect(engine)
        fks = inspector.get_foreign_keys("document_section")
        referred_tables = {fk["referred_table"] for fk in fks}
        assert "document" in referred_tables
        assert "section" in referred_tables

    def test_foreign_keys_on_entity(self, engine):
        inspector = sqlalchemy.inspect(engine)
        fks = inspector.get_foreign_keys("entity")
        referred_tables = {fk["referred_table"] for fk in fks}
        assert "section" in referred_tables
