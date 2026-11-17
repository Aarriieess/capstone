from decimal import Decimal
from sqlalchemy import (
    UUID as SQLUUID,
    BigInteger,
    Boolean,
    ForeignKey,
    Numeric,
    String,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship
from typing import TYPE_CHECKING
from app.db.base import Base

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient
    from app.models.users import User
    from app.models.user_recipe_plans import UserRecipePlan


class MarketListItem(Base):
    __tablename__ = "market_list_items"

    market_item_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    plan_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("user_recipe_plans.plan_id", ondelete="CASCADE"),
        nullable=False,
    )

    user_id: Mapped[str] = mapped_column(
        SQLUUID(as_uuid=True),
        ForeignKey("users.user_id", ondelete="CASCADE"),
        nullable=False,
    )

    ingredient_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("ingredients.ingredient_id", ondelete="CASCADE"),
        nullable=False,
    )

    needed_quantity: Mapped[Decimal | None] = mapped_column(
        Numeric(10, 2),
        nullable=True,
    )

    needed_unit: Mapped[str | None] = mapped_column(
        String,
        nullable=True,
    )

    package_summary: Mapped[str | None] = mapped_column(
        String,
        nullable=True,
    )

    price_source: Mapped[str | None] = mapped_column(
        String,
        nullable=True,
    )

    price_date: Mapped[str | None] = mapped_column(
        String,
        nullable=True,
    )

    estimated_cost: Mapped[Decimal | None] = mapped_column(
        Numeric(10, 2),
        nullable=True,
    )

    is_checked: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )

    plan: Mapped["UserRecipePlan"] = relationship(back_populates="market_items")
    user: Mapped["User"] = relationship(back_populates="market_list_items")
    ingredient: Mapped["Ingredient"] = relationship()

