from datetime import date
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Boolean, CheckConstraint, Date, Enum, ForeignKey, Numeric, Text, UniqueConstraint, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import PriceSource, Unit

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient


class IngredientPrice(Base):
    __tablename__ = "ingredient_prices"

    ingredient_price_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("ingredients.ingredient_id"),
        nullable=False,
    )

    source: Mapped[PriceSource] = mapped_column(
        Enum(PriceSource, name="price_source", create_type=False),
        nullable=False,
    )

    amount: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False,
    )

    unit: Mapped[Unit] = mapped_column(
        Enum(Unit, name="unit", create_type=False),
        nullable=False,
    )

    price: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False,
    )

    price_date: Mapped[date] = mapped_column(
        Date,
        nullable=False,
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    source_note: Mapped[str | None] = mapped_column(
        Text,
        nullable=True,
    )

    __table_args__ = (
        CheckConstraint("amount > 0", name="ck_ingredient_prices_amount_positive"),
        CheckConstraint("price > 0", name="ck_ingredient_prices_price_positive"),
        UniqueConstraint(
            "ingredient_id",
            "source",
            "amount",
            "unit",
            name="uq_ingredient_prices_ingredient_source_amount_unit",
        ),
    )

    ingredient: Mapped["Ingredient"] = relationship(back_populates="prices")
