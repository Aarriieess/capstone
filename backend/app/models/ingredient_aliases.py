from typing import TYPE_CHECKING
from sqlalchemy import BigInteger, ForeignKey, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient

class IngredientAlias(Base):
    __tablename__ = "ingredient_aliases"

    ingredient_alias_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("ingredients.ingredient_id"),
        nullable=False,
    )

    alias_text: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    __table_args__ = (
        UniqueConstraint(
            "alias_text",
            name="uq_ingredient_alias_text",
        ),
    )

    ingredient: Mapped["Ingredient"] = relationship(back_populates="aliases")



