"""add enums and update ingredient aliases

Revision ID: d8d2c0a11562
Revises: 3798bdb9be26
Create Date: 2026-09-09 21:00:36.289597

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "d8d2c0a11562"
down_revision: Union[str, Sequence[str], None] = "3798bdb9be26"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""


    # One YOLO label/alias should map to only one ingredient.
    op.create_unique_constraint(
        "uq_ingredient_alias_text",
        "ingredient_aliases",
        ["alias_text"],
    )

    # alias_source is no longer needed because this table
    # is dedicated to YOLO ingredient mappings.
    op.drop_column(
        "ingredient_aliases",
        "alias_source",
    )


    # Create PostgreSQL enum types explicitly.
    meal_type_enum = sa.Enum(
        "Breakfast",
        "Lunch",
        "Dinner",
        "Merienda",
        "Dessert",
        name="meal_type_enum",
    )

    difficulty_enum = sa.Enum(
        "Beginner",
        "Intermediate",
        "Advanced",
        name="difficulty_enum",
    )

    price_source_enum = sa.Enum(
        "DA",
        "SM",
        name="price_source_enum",
    )

    meal_type_enum.create(op.get_bind(), checkfirst=True)
    difficulty_enum.create(op.get_bind(), checkfirst=True)
    price_source_enum.create(op.get_bind(), checkfirst=True)


    op.alter_column(
        "recipes",
        "meal_type",
        existing_type=sa.VARCHAR(),
        type_=meal_type_enum,
        existing_nullable=False,
        postgresql_using="meal_type::meal_type_enum",
    )

    op.alter_column(
        "recipes",
        "difficulty",
        existing_type=sa.VARCHAR(),
        type_=difficulty_enum,
        existing_nullable=False,
        postgresql_using="difficulty::difficulty_enum",
    )


    op.alter_column(
        "ingredient_prices",
        "source",
        existing_type=sa.VARCHAR(),
        type_=price_source_enum,
        existing_nullable=False,
        postgresql_using="source::price_source_enum",
    )


def downgrade() -> None:
    """Downgrade schema."""


    op.alter_column(
        "ingredient_prices",
        "source",
        existing_type=sa.Enum(
            "DA",
            "SM",
            name="price_source_enum",
        ),
        type_=sa.VARCHAR(),
        existing_nullable=False,
        postgresql_using="source::text",
    )

    op.alter_column(
        "recipes",
        "difficulty",
        existing_type=sa.Enum(
            "Easy",
            "Medium",
            "Hard",
            name="difficulty_enum",
        ),
        type_=sa.VARCHAR(),
        existing_nullable=False,
        postgresql_using="difficulty::text",
    )

    op.alter_column(
        "recipes",
        "meal_type",
        existing_type=sa.Enum(
            "Breakfast",
            "Lunch",
            "Dinner",
            "Merienda",
            "Dessert",
            name="meal_type_enum",
        ),
        type_=sa.VARCHAR(),
        existing_nullable=False,
        postgresql_using="meal_type::text",
    )



    op.execute("DROP TYPE IF EXISTS price_source_enum")
    op.execute("DROP TYPE IF EXISTS difficulty_enum")
    op.execute("DROP TYPE IF EXISTS meal_type_enum")



    op.add_column(
        "ingredient_aliases",
        sa.Column(
            "alias_source",
            sa.VARCHAR(),
            nullable=False,
        ),
    )

    op.drop_constraint(
        "uq_ingredient_alias_text",
        "ingredient_aliases",
        type_="unique",
    )