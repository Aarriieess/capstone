from typing import TYPE_CHECKING
from datetime import datetime, timezone
from uuid import UUID, uuid4

from sqlalchemy import UUID as SQLUUID, Boolean, DateTime, String, func, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.refresh_tokens import RefreshToken
    from app.models.user_preferences import UserPreferences
    from app.models.user_recipe_plans import MarketListItem, UserRecipePlan


class User(Base):
    __tablename__ = "users"

    user_id: Mapped[UUID] = mapped_column(
        SQLUUID(as_uuid=True),
        primary_key=True,
        default=uuid4,
    )

    email: Mapped[str] = mapped_column(
        String,
        nullable=False,
        unique=True,
    )

    password_hash: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    display_name: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        server_default=func.now(),
        nullable=False,
    )

    is_email_verified: Mapped[bool] = mapped_column(
        Boolean, 
        default=False, 
        server_default=text("false"), 
        nullable=False
    )

    verification_code_hash: Mapped[str | None] = mapped_column(
        String, 
        nullable=True
    )

    verification_expires_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), 
        nullable=True
    )

    refresh_tokens: Mapped[list["RefreshToken"]] = relationship(back_populates="user", cascade="all, delete-orphan")
    preferences: Mapped["UserPreferences | None"] = relationship(
        back_populates="user",
        uselist=False,
        cascade="all, delete-orphan",
    )
    recipe_plans: Mapped[list["UserRecipePlan"]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
    )
    market_list_items: Mapped[list["MarketListItem"]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
    )