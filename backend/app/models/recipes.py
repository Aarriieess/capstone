from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, Enum, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.recipe_ingredients import RecipeIngredient
    from app.models.favorites import Favorite

class Recipe(Base):
    __tablename__ = "recipes"

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,     
        primary_key=True,
        autoincrement=True
    )

    name: Mapped[str] = mapped_column(
        String,
        nullable=False
    )

    servings: Mapped[int] = mapped_column(
        Integer,
        nullable=False
    )

    instructions: Mapped[str] = mapped_column(
        Text,
        nullable=False
    )

    meal_type: Mapped[str] = mapped_column(
        Enum(
            "Breakfast",
            "Lunch",
            "Dinner",
            "Dessert",
            "Merienda",
            name="meal_type_enum",
        ),
        nullable=False,
    )

    difficulty: Mapped[str] = mapped_column(
        Enum(
            "Beginner",
            "Intermediate",
            "Advanced",
            name="difficulty_enum",
        ),
        nullable=False,
    )

    cook_time_minutes: Mapped[int] = mapped_column(
        Integer,
        nullable=False
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        nullable=False
    )

    recipe_ingredients: Mapped[list["RecipeIngredient"]] = relationship(back_populates="recipe")
    favorites: Mapped[list["Favorite"]] = relationship(back_populates="recipe")




