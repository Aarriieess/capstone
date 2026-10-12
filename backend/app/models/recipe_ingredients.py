from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, Enum, ForeignKey, Numeric, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import Unit

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient
    from app.models.recipes import Recipe
    from app.models.substitutes import Substitute


class RecipeIngredient(Base):
    __tablename__ = "recipe_ingredients"

    recipe_ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("recipes.recipe_id"),
        nullable=False,
    )

    ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("ingredients.ingredient_id"),
        nullable=False,
    )

    is_core_ingredient: Mapped[bool] = mapped_column(
        Boolean,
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

    __table_args__ = (
        UniqueConstraint(
            "recipe_id",
            "ingredient_id",
            name="uq_recipe_ingredients_recipe_ingredient",
        ),
    )

    recipe: Mapped["Recipe"] = relationship(back_populates="recipe_ingredients")
    ingredient: Mapped["Ingredient"] = relationship(back_populates="recipe_ingredients")
    substitutes: Mapped[list["Substitute"]] = relationship(
        back_populates="recipe_ingredient",
        cascade="all, delete-orphan",
    )