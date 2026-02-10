"""Quick smoke-test: print the DDL that Atlas will consume."""

from app.models import Base


def main():
    for table in Base.metadata.sorted_tables:
        print(f"  - {table.name}")
    print(f"\n{len(Base.metadata.sorted_tables)} tables registered with SQLAlchemy")


if __name__ == "__main__":
    main()
