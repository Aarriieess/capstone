from typing import TYPE_CHECKING
from datetime import datetime, timezone
from uuid import UUID

from sqlalchemy import UUID as SQLUUID, BigInteger, DateTime, ForeignKey, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.users import User
    from app.models.recipes import Recipe

class Favorite(Base):
    __tablename__ = "favorites"

    favorites_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    user_id: Mapped[UUID] = mapped_column(
        SQLUUID(as_uuid=True),
        ForeignKey("users.user_id"),
        nullable=False,
    )

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("recipes.recipe_id"),
        nullable=False,
    )

    saved_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    __table_args__ = (
        UniqueConstraint(
            "user_id",
            "recipe_id",
            name="uq_favorite_user_recipe",
        ),
    )

    user: Mapped["User"] = relationship(back_populates="favorites")
    recipes: Mapped["Recipe"] = relationship(back_populates="favorites")