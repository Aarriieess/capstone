from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, ForeignKey, Numeric, String, Text, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.recipes import Recipe


class RecipeNutrition(Base):
    __tablename__ = "recipe_nutrition"

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("recipes.recipe_id", ondelete="CASCADE"),
        primary_key=True,
    )

    calories: Mapped[Decimal] = mapped_column(
        Numeric(7, 2),
        nullable=False,
    )

    protein_g: Mapped[Decimal] = mapped_column(
        Numeric(7, 2),
        nullable=False,
    )

    carbohydrates_g: Mapped[Decimal] = mapped_column(
        Numeric(7, 2),
        nullable=False,
    )

    fat_g: Mapped[Decimal] = mapped_column(
        Numeric(7, 2),
        nullable=False,
    )

    fiber_g: Mapped[Decimal] = mapped_column(
        Numeric(7, 2),
        nullable=False,
    )

    sugar_g: Mapped[Decimal] = mapped_column(
        Numeric(7, 2),
        nullable=False,
    )

    sodium_mg: Mapped[Decimal] = mapped_column(
        Numeric(8, 2),
        nullable=False,
    )

    is_estimate: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    source: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    source_note: Mapped[str | None] = mapped_column(
        Text,
        nullable=True,
    )

    recipe: Mapped["Recipe"] = relationship(back_populates="nutrition")
