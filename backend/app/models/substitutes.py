from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, Enum, ForeignKey, Numeric, Text, UniqueConstraint, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import Unit

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient
    from app.models.recipe_ingredients import RecipeIngredient


class Substitute(Base):
    __tablename__ = "substitutes"

    substitute_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    recipe_ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("recipe_ingredients.recipe_ingredient_id", ondelete="CASCADE"),
        nullable=False,
    )

    substitute_ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("ingredients.ingredient_id"),
        nullable=False,
    )

    quantity: Mapped[Decimal | None] = mapped_column(
        Numeric(10, 2),
        nullable=True,
    )

    unit: Mapped[Unit | None] = mapped_column(
        Enum(Unit, name="unit", create_type=False),
        nullable=True,
    )

    note: Mapped[str | None] = mapped_column(
        Text,
        nullable=True,
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    __table_args__ = (
        UniqueConstraint(
            "recipe_ingredient_id",
            "substitute_ingredient_id",
            name="uq_substitutes_recipe_ingredient_substitute",
        ),
    )

    recipe_ingredient: Mapped["RecipeIngredient"] = relationship(back_populates="substitutes")
    substitute_ingredient: Mapped["Ingredient"] = relationship(back_populates="substitutes")
