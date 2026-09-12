from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, String
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.recipe_ingredients import RecipeIngredient
    from app.models.substitutes import Substitute
    from app.models.ingredient_aliases import IngredientAlias
    from app.models.ingredient_prices import IngredientPrice

class Ingredient(Base):
    __tablename__ = "ingredients"
    
    ingredient_id: Mapped[int] = mapped_column(
        BigInteger, 
        primary_key=True,
        autoincrement=True
    )

    name: Mapped[str] = mapped_column(
        String,
        nullable=False
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        nullable=False
    )

    recipe_ingredients: Mapped[list["RecipeIngredient"]] = relationship(back_populates="ingredient")
    substitutes: Mapped[list["Substitute"]] = relationship(back_populates="substitute_ingredient")
    aliases: Mapped["IngredientAlias"] = relationship(back_populates="ingredient")
    prices: Mapped[list["IngredientPrice"]] = relationship(back_populates="ingredient")




