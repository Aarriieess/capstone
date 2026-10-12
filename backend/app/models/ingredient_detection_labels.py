from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient


class IngredientDetectionLabel(Base):
    __tablename__ = "ingredient_detection_labels"

    detection_label_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("ingredients.ingredient_id"),
        nullable=False,
    )

    label: Mapped[str] = mapped_column(
        String,
        nullable=False,
        unique=True,
    )

    ingredient: Mapped["Ingredient"] = relationship(back_populates="detection_labels")
