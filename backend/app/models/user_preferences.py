from datetime import datetime
from typing import TYPE_CHECKING
from uuid import UUID

from sqlalchemy import DateTime, ForeignKey, UUID as SQLUUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.encryption import EncryptedJSON
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.users import User


class UserPreferences(Base):
    __tablename__ = "user_preferences"

    user_id: Mapped[UUID] = mapped_column(
        SQLUUID(as_uuid=True),
        ForeignKey("users.user_id", ondelete="CASCADE"),
        primary_key=True,
    )

    dietary_pattern: Mapped[list[str] | None] = mapped_column(
        EncryptedJSON(),
        nullable=True,
    )

    allergy: Mapped[list[str] | None] = mapped_column(
        EncryptedJSON(),
        nullable=True,
    )

    nutrition_goal: Mapped[str | None] = mapped_column(
        EncryptedJSON(),
        nullable=True,
    )

    avoided_ingredient_ids: Mapped[list[int] | None] = mapped_column(
        EncryptedJSON(),
        nullable=True,
    )

    avoided_categories: Mapped[list[str] | None] = mapped_column(
        EncryptedJSON(),
        nullable=True,
    )

    privacy_consent_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )

    user: Mapped["User"] = relationship(back_populates="preferences")
