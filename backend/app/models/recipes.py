from typing import TYPE_CHECKING, Any

from sqlalchemy import BigInteger, Boolean, CheckConstraint, Enum, Integer, String, Text, text
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import AllergenType, DietaryPattern, Difficulty, MealType, RecipeCategory

if TYPE_CHECKING:
    from app.models.recipe_ingredients import RecipeIngredient
    from app.models.recipe_nutrition import RecipeNutrition
    from app.models.recipe_videos import RecipeVideo


class Recipe(Base):
    __tablename__ = "recipes"

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    name: Mapped[str] = mapped_column(
        String,
        unique=True,
        nullable=False,
    )

    description: Mapped[str | None] = mapped_column(
        Text,
        nullable=True,
    )

    servings: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
    )

    instructions: Mapped[list[Any]] = mapped_column(
        JSONB,
        nullable=False,
    )

    meal_type: Mapped[list[MealType]] = mapped_column(
        ARRAY(Enum(MealType, name="meal_type", create_type=False)),
        nullable=False,
    )

    category: Mapped[RecipeCategory] = mapped_column(
        Enum(RecipeCategory, name="recipe_category", create_type=False),
        nullable=False,
    )

    difficulty: Mapped[Difficulty] = mapped_column(
        Enum(Difficulty, name="difficulty", create_type=False),
        nullable=False,
    )

    cook_time_minutes: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
    )

    dietary_pattern: Mapped[list[DietaryPattern]] = mapped_column(
        ARRAY(Enum(DietaryPattern, name="dietary_pattern", create_type=False)),
        nullable=False,
        server_default="{}",
    )

    allergy: Mapped[list[AllergenType]] = mapped_column(
        ARRAY(Enum(AllergenType, name="allergen_type", create_type=False)),
        nullable=False,
        server_default="{}",
    )

    is_allergen_verified: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    __table_args__ = (
        CheckConstraint("servings > 0", name="ck_recipes_servings_positive"),
    )

    recipe_ingredients: Mapped[list["RecipeIngredient"]] = relationship(
        back_populates="recipe",
        cascade="all, delete-orphan",
    )
    nutrition: Mapped["RecipeNutrition | None"] = relationship(
        back_populates="recipe",
        uselist=False,
        cascade="all, delete-orphan",
    )
    video: Mapped["RecipeVideo | None"] = relationship(
        back_populates="recipe",
        uselist=False,
        cascade="all, delete-orphan",
    )
