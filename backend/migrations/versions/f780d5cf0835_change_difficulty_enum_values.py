"""change difficulty enum values

Revision ID: f780d5cf0835
Revises: d8d2c0a11562
Create Date: 2026-09-10 11:40:27.385087
"""

from typing import Sequence, Union

from alembic import op


revision: str = "f780d5cf0835"
down_revision: Union[str, Sequence[str], None] = "d8d2c0a11562"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.execute("""
        ALTER TYPE difficulty_enum
        RENAME TO difficulty_enum_old
    """)

    op.execute("""
        CREATE TYPE difficulty_enum AS ENUM (
            'Beginner',
            'Intermediate',
            'Advanced'
        )
    """)

    op.execute("""
        ALTER TABLE recipes
        ALTER COLUMN difficulty
        TYPE difficulty_enum
        USING (
            CASE difficulty::text
                WHEN 'Easy' THEN 'Beginner'
                WHEN 'Medium' THEN 'Intermediate'
                WHEN 'Hard' THEN 'Advanced'
            END
        )::difficulty_enum
    """)

    op.execute("""
        DROP TYPE difficulty_enum_old
    """)


def downgrade() -> None:
    op.execute("""
        ALTER TYPE difficulty_enum
        RENAME TO difficulty_enum_old
    """)

    op.execute("""
        CREATE TYPE difficulty_enum AS ENUM (
            'Easy',
            'Medium',
            'Hard'
        )
    """)

    op.execute("""
        ALTER TABLE recipes
        ALTER COLUMN difficulty
        TYPE difficulty_enum
        USING (
            CASE difficulty::text
                WHEN 'Beginner' THEN 'Easy'
                WHEN 'Intermediate' THEN 'Medium'
                WHEN 'Advanced' THEN 'Hard'
            END
        )::difficulty_enum
    """)

    op.execute("""
        DROP TYPE difficulty_enum_old
    """)
