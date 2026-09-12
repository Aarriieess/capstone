"""rename price_php to price

Revision ID: 9bee6e75fdf6
Revises: 6464ac7d806e
Create Date: 2026-09-12 15:23:37.393936

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '9bee6e75fdf6'
down_revision: Union[str, Sequence[str], None] = '6464ac7d806e'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.alter_column(
        'ingredient_prices',
        'price_php',
        new_column_name='price',
    )

    op.create_unique_constraint(
        None,
        'users',
        ['email'],
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_constraint(
        None,
        'users',
        type_='unique',
    )

    op.alter_column(
        'ingredient_prices',
        'price',
        new_column_name='price_php',
    )
