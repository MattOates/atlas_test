from sqlalchemy import ForeignKey, Integer, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base


class DocumentSection(Base):
    """Association table linking documents to sections with ordering."""

    __tablename__ = "document_section"
    __table_args__ = (
        UniqueConstraint("document_id", "position", name="uq_document_position"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    document_id: Mapped[int] = mapped_column(
        ForeignKey("document.id", ondelete="CASCADE"), nullable=False
    )
    section_id: Mapped[int] = mapped_column(
        ForeignKey("section.id", ondelete="CASCADE"), nullable=False
    )
    position: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    # Relationships
    document: Mapped["Document"] = relationship(
        "Document", back_populates="document_sections"
    )
    section: Mapped["Section"] = relationship(
        "Section", back_populates="document_sections"
    )

    def __repr__(self) -> str:
        return (
            f"<DocumentSection(document_id={self.document_id}, "
            f"section_id={self.section_id}, position={self.position})>"
        )
