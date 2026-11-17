from datetime import datetime, timezone
from decimal import Decimal
from typing import TYPE_CHECKING, Any

from sqlalchemy import (
    JSON,
    UUID as SQLUUID,
    BigInteger,
    Boolean,
    DateTime,
    Enum as SQLEnum,
    ForeignKey,
    Integer,
    Numeric,
    String,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import PlanStatus

if TYPE_CHECKING:
    from app.models.ingredients import Ingredient
    from app.models.recipes import Recipe
    from app.models.users import User
    from app.models.market_list_item import MarketListItem


class UserRecipePlan(Base):
    __tablename__ = "user_recipe_plans"

    plan_id: Mapped[int] = mapped_column(
        BigInteger,
        primary_key=True,
        autoincrement=True,
    )

    user_id: Mapped[str] = mapped_column(
        SQLUUID(as_uuid=True),
        ForeignKey("users.user_id", ondelete="CASCADE"),
        nullable=False,
    )

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("recipes.recipe_id", ondelete="CASCADE"),
        nullable=False,
    )

    status: Mapped[PlanStatus] = mapped_column(
        SQLEnum(PlanStatus, name="plan_status_enum"),
        nullable=False,
        default=PlanStatus.SAVED,
    )

    desired_servings: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=1,
    )

    selected_substitutions: Mapped[dict[str, Any]] = mapped_column(
        JSON,
        nullable=False,
        default=dict,
    )

    estimated_cost: Mapped[Decimal | None] = mapped_column(
        Numeric(10, 2),
        nullable=True,
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        server_default=func.now(),
        nullable=False,
    )

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        server_default=func.now(),
        nullable=False,
    )

    completed_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )

    user: Mapped["User"] = relationship(back_populates="recipe_plans")
    recipe: Mapped["Recipe"] = relationship()
    market_items: Mapped[list["MarketListItem"]] = relationship(
        back_populates="plan",
        cascade="all, delete-orphan",
    )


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


