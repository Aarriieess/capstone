from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, ForeignKey, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.recipes import Recipe
    from app.models.ingredients import Ingredient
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

    quantity: Mapped[Decimal | None] = mapped_column(
        Numeric(10, 2),
        nullable=True,
    )

    unit: Mapped[str | None] = mapped_column(
        String,
        nullable=True,
    )

    is_required: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        nullable=False,
    )

    is_core_ingredient: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        nullable=False,
    )

    note: Mapped[str | None] = mapped_column(
        String,
        nullable=True,
    )

    recipe: Mapped["Recipe"] = relationship(
        back_populates="recipe_ingredients"
    )
    
    ingredient: Mapped["Ingredient"] = relationship(
        back_populates="recipe_ingredients"
    )

    substitutes: Mapped[list["Substitute"]] = relationship(back_populates="recipe_ingredient")