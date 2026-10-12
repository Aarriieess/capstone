from typing import TYPE_CHECKING
from uuid import UUID

from sqlalchemy import UUID as SQLUUID, Enum, ForeignKey
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import AllergenType, DietaryPattern, NutritionGoal

if TYPE_CHECKING:
    from app.models.users import User


class UserPreferences(Base):
    __tablename__ = "user_preferences"

    user_id: Mapped[UUID] = mapped_column(
        SQLUUID(as_uuid=True),
        ForeignKey("users.user_id", ondelete="CASCADE"),
        primary_key=True,
    )

    dietary_pattern: Mapped[list[DietaryPattern] | None] = mapped_column(
        ARRAY(Enum(DietaryPattern, name="dietary_pattern", create_type=False)),
        nullable=True,
    )

    allergy: Mapped[list[AllergenType] | None] = mapped_column(
        ARRAY(Enum(AllergenType, name="allergen_type", create_type=False)),
        nullable=True,
    )

    nutrition_goal: Mapped[NutritionGoal | None] = mapped_column(
        Enum(NutritionGoal, name="nutrition_goal", create_type=False),
        nullable=True,
    )

    user: Mapped["User"] = relationship(back_populates="preferences")
