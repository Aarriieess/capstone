from typing import TYPE_CHECKING
from datetime import datetime, timezone
from decimal import Decimal

from sqlalchemy import BigInteger, Boolean, DateTime, Enum, ForeignKey, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient

class IngredientPrice(Base):
    __tablename__ = "ingredient_prices"

    ingredient_price_id: Mapped[int] = mapped_column(
        BigInteger, 
        primary_key=True,
        autoincrement=True
    )
    
    ingredient_id: Mapped[int] = mapped_column(
        BigInteger, 
        ForeignKey("ingredients.ingredient_id"),
        nullable=False
    )

    amount: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False
    )

    unit: Mapped[str] = mapped_column(
        String,
        nullable=False
    )

    package_type: Mapped[str | None] = mapped_column(
        String,
        nullable=True
    )

    price: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False
    )

    source: Mapped[str] = mapped_column(
        Enum(
            "DA",
            "SM",
            name="price_source_enum",
        ),
        nullable=False,
    )

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        nullable=False
    )

    ingredient: Mapped["Ingredient"] = relationship(back_populates="prices")

    




