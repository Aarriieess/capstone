from typing import TYPE_CHECKING
from decimal import Decimal

from sqlalchemy import BigInteger, Boolean, ForeignKey, Numeric
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.recipe_ingredients import RecipeIngredient
    from app.models.ingredients import Ingredient

class Substitute(Base):
    __tablename__ = "substitutes"

    substitute_id: Mapped[int] = mapped_column(
        BigInteger, 
        primary_key=True,
        autoincrement=True
    )

    recipe_ingredient_id: Mapped[int] = mapped_column(
        BigInteger, 
        ForeignKey("recipe_ingredients.recipe_ingredient_id"),
        nullable=False
    )

    substitute_ingredient_id: Mapped[int] = mapped_column(
        BigInteger, 
        ForeignKey("ingredients.ingredient_id"),
        nullable=False
    )

    amount_ratio: Mapped[Decimal] = mapped_column( 
        Numeric(10, 2),
        nullable=False
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean, 
        default=True,
        nullable=False
    )

    recipe_ingredient: Mapped["RecipeIngredient"] = relationship(back_populates="substitutes")
    ingredient: Mapped["Ingredient"] = relationship(back_populates="substitutes")


