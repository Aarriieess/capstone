from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, Enum, String, Text, text
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import AllergenType, DietFlag, IngredientCategory 

if TYPE_CHECKING:
    from app.models.ingredient_detection_labels import IngredientDetectionLabel
    from app.models.ingredient_prices import IngredientPrice
    from app.models.recipe_ingredients import RecipeIngredient
    from app.models.substitutes import Substitute


class Ingredient(Base):
    __tablename__ = "ingredients"

    ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    name: Mapped[str] = mapped_column(
        String,
        unique=True,
        nullable=False,
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    category: Mapped[IngredientCategory] = mapped_column(
        Enum(IngredientCategory, name="ingredient_category", create_type=False), 
        nullable=False, 
        default=IngredientCategory.OTHER, 
        server_default=text("'OTHER'")
    )

    allergy: Mapped[list[AllergenType] | None] = mapped_column(
        ARRAY(Enum(AllergenType, name="allergen_type", create_type=False)),
        nullable=True,
    )

    allergen_source_note: Mapped[str | None] = mapped_column(
        Text,
        nullable=True
    )

    is_allergen_verified: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False
    )

    diet_flag: Mapped[list[DietFlag] | None] = mapped_column(
        ARRAY(Enum(DietFlag, name="diet_flag", create_type=False)),
        nullable=True,
    )

    recipe_ingredients: Mapped[list["RecipeIngredient"]] = relationship(back_populates="ingredient")
    substitutes: Mapped[list["Substitute"]] = relationship(back_populates="substitute_ingredient")
    detection_labels: Mapped[list["IngredientDetectionLabel"]] = relationship(back_populates="ingredient")
    prices: Mapped[list["IngredientPrice"]] = relationship(back_populates="ingredient")
