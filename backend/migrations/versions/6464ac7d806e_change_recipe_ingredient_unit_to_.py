"""change recipe ingredient unit to nullable

Revision ID: 6464ac7d806e
Revises: f780d5cf0835
Create Date: 2026-09-10 12:04:47.319951

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '6464ac7d806e'
down_revision: Union[str, Sequence[str], None] = 'f780d5cf0835'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.alter_column(
        "recipe_ingredients",
        "unit",
        existing_type=sa.String(),
        nullable=True,
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.alter_column(
        "recipe_ingredients",
        "unit",
        existing_type=sa.String(),
        nullable=False,
    )