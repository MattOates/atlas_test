"""Shared pytest fixtures for testcontainers PostgreSQL."""

import pytest
import sqlalchemy
from testcontainers.postgres import PostgresContainer

from app.models.base import Base


@pytest.fixture(scope="session")
def postgres_container():
    """Start a PostgreSQL 16 container for the entire test session."""
    with PostgresContainer("postgres:16", dbname="atlas_test") as pg:
        yield pg


@pytest.fixture(scope="session")
def db_url(postgres_container):
    """Return a raw psycopg2 connection URL (no driver prefix)."""
    return postgres_container.get_connection_url()


@pytest.fixture(scope="session")
def engine(db_url):
    """Create a SQLAlchemy engine connected to the test container."""
    eng = sqlalchemy.create_engine(db_url)
    # Create all tables via SQLAlchemy metadata (quick sanity check path)
    Base.metadata.create_all(eng)
    yield eng
    eng.dispose()


@pytest.fixture()
def session(engine):
    """Provide a transactional session that rolls back after each test."""
    connection = engine.connect()
    transaction = connection.begin()
    Session = sqlalchemy.orm.sessionmaker(bind=connection)
    sess = Session()
    yield sess
    sess.close()
    transaction.rollback()
    connection.close()
