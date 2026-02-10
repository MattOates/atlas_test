import datetime

from sqlalchemy import DateTime, Float, ForeignKey, Integer, String, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base


class Entity(Base):
    """A named entity (person, place, organization, etc.) found in a section."""

    __tablename__ = "entity"

    id: Mapped[int] = mapped_column(primary_key=True)
    section_id: Mapped[int] = mapped_column(
        ForeignKey("section.id", ondelete="CASCADE"), nullable=False
    )
    name: Mapped[str] = mapped_column(String(300), nullable=False)
    entity_type: Mapped[str] = mapped_column(
        String(50), nullable=False
    )  # PERSON, ORG, LOCATION, DATE, etc.
    start_offset: Mapped[int] = mapped_column(Integer, nullable=False)
    end_offset: Mapped[int] = mapped_column(Integer, nullable=False)
    confidence: Mapped[float] = mapped_column(Float, default=1.0)
    created_at: Mapped[datetime.datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

    # Relationships
    section: Mapped["Section"] = relationship("Section", back_populates="entities")

    def __repr__(self) -> str:
        return f"<Entity(id={self.id}, name={self.name!r}, type={self.entity_type!r})>"
