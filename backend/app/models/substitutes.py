from decimal import Decimal

from sqlalchemy import BigInteger, Boolean, ForeignKey, Numeric
from sqlalchemy.orm import Mapped, mapped_column
from app.db.base import Base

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



