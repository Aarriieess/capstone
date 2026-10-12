from datetime import date
from typing import TYPE_CHECKING

from sqlalchemy import BigInteger, Date, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.recipes import Recipe


class RecipeVideo(Base):
    __tablename__ = "recipe_videos"

    recipe_id: Mapped[int] = mapped_column(
        BigInteger,
        ForeignKey("recipes.recipe_id", ondelete="CASCADE"),
        primary_key=True,
    )

    youtube_video_id: Mapped[str] = mapped_column(
        String(11),
        nullable=False,
    )

    video_url: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    thumbnail_url: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    channel_name: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    video_title: Mapped[str] = mapped_column(
        String,
        nullable=False,
    )

    accessed_on: Mapped[date] = mapped_column(
        Date,
        nullable=False,
    )

    recipe: Mapped["Recipe"] = relationship(back_populates="video")
