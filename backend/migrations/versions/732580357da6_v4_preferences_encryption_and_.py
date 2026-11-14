"""v4_preferences_encryption_and_ingredient_safety

Revision ID: 732580357da6
Revises: 3535425e8adb
Create Date: 2026-11-13 10:39:56.193514

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


# revision identifiers, used by Alembic.
revision: str = '732580357da6'
down_revision: Union[str, Sequence[str], None] = '3535425e8adb'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema to v4 preferences encryption and ingredient safety."""
    # 1. Expand existing PostgreSQL ENUMs
    for value in ("MILK", "TREE_NUTS", "SESAME"):
        op.execute(f"ALTER TYPE allergen_type ADD VALUE IF NOT EXISTS '{value}'")

    for value in ("PESCATARIAN", "PORK_FREE"):
        op.execute(f"ALTER TYPE dietary_pattern ADD VALUE IF NOT EXISTS '{value}'")

    # 2. Create ingredient_category ENUM
    ingredient_category_enum = postgresql.ENUM(
        "POULTRY",
        "PORK",
        "BEEF",
        "FISH",
        "SHELLFISH",
        "VEGETABLE",
        "FRUIT",
        "DAIRY_EGG",
        "LEGUME_NUT_SEED",
        "NOODLES_GRAIN",
        "CONDIMENT_SAUCE",
        "SPICE_HERB",
        "OIL_FAT",
        "OTHER",
        name="ingredient_category",
        create_type=False,
    )
    ingredient_category_enum.create(op.get_bind(), checkfirst=True)

    # 3. Update ingredients table
    op.add_column(
        "ingredients",
        sa.Column(
            "category",
            ingredient_category_enum,
            nullable=False,
            server_default=sa.text("'OTHER'"),
        ),
    )
    op.add_column(
        "ingredients",
        sa.Column("allergen_source_note", sa.Text(), nullable=True),
    )
    op.add_column(
        "ingredients",
        sa.Column(
            "is_allergen_verified",
            sa.Boolean(),
            nullable=False,
            server_default=sa.text("true"),
        ),
    )

    # 4. Update recipes table
    op.add_column(
        "recipes",
        sa.Column(
            "is_allergen_verified",
            sa.Boolean(),
            nullable=False,
            server_default=sa.text("true"),
        ),
    )

    # 5. Update user_preferences table for AES-GCM encrypted TEXT + avoidance + consent
    op.execute(
        "UPDATE user_preferences SET dietary_pattern = NULL, allergy = NULL, nutrition_goal = NULL"
    )
    op.alter_column(
        "user_preferences",
        "dietary_pattern",
        existing_type=postgresql.ARRAY(
            postgresql.ENUM("VEGETARIAN", "VEGAN", "HALAL", name="dietary_pattern", create_type=False)
        ),
        type_=sa.Text(),
        existing_nullable=True,
        postgresql_using="NULL::text",
    )
    op.alter_column(
        "user_preferences",
        "allergy",
        existing_type=postgresql.ARRAY(
            postgresql.ENUM("FISH", "SHELLFISH", "PEANUT", "EGG", "SOY", "WHEAT", name="allergen_type", create_type=False)
        ),
        type_=sa.Text(),
        existing_nullable=True,
        postgresql_using="NULL::text",
    )
    op.alter_column(
        "user_preferences",
        "nutrition_goal",
        existing_type=postgresql.ENUM(
            "BALANCED", "HIGH_PROTEIN", "LOW_SODIUM", "LOW_FAT",
            "LOW_SUGAR", "LOW_CARB", "HIGH_FIBER", "LOW_CALORIE",
            name="nutrition_goal",
            create_type=False,
        ),
        type_=sa.Text(),
        existing_nullable=True,
        postgresql_using="NULL::text",
    )
    op.add_column(
        "user_preferences",
        sa.Column("avoided_ingredient_ids", sa.Text(), nullable=True),
    )
    op.add_column(
        "user_preferences",
        sa.Column("avoided_categories", sa.Text(), nullable=True),
    )
    op.add_column(
        "user_preferences",
        sa.Column("privacy_consent_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    """Downgrade schema back to v3 baseline."""
    op.drop_column("user_preferences", "privacy_consent_at")
    op.drop_column("user_preferences", "avoided_categories")
    op.drop_column("user_preferences", "avoided_ingredient_ids")

    op.execute(
        "UPDATE user_preferences SET dietary_pattern = NULL, allergy = NULL, nutrition_goal = NULL"
    )
    op.alter_column(
        "user_preferences",
        "nutrition_goal",
        existing_type=sa.Text(),
        type_=postgresql.ENUM(
            "BALANCED", "HIGH_PROTEIN", "LOW_SODIUM", "LOW_FAT",
            "LOW_SUGAR", "LOW_CARB", "HIGH_FIBER", "LOW_CALORIE",
            name="nutrition_goal",
            create_type=False,
        ),
        existing_nullable=True,
        postgresql_using="NULL::nutrition_goal",
    )
    op.alter_column(
        "user_preferences",
        "allergy",
        existing_type=sa.Text(),
        type_=postgresql.ARRAY(
            postgresql.ENUM("FISH", "SHELLFISH", "PEANUT", "EGG", "SOY", "WHEAT", name="allergen_type", create_type=False)
        ),
        existing_nullable=True,
        postgresql_using="NULL::allergen_type[]",
    )
    op.alter_column(
        "user_preferences",
        "dietary_pattern",
        existing_type=sa.Text(),
        type_=postgresql.ARRAY(
            postgresql.ENUM("VEGETARIAN", "VEGAN", "HALAL", name="dietary_pattern", create_type=False)
        ),
        existing_nullable=True,
        postgresql_using="NULL::dietary_pattern[]",
    )

    op.drop_column("recipes", "is_allergen_verified")

    op.drop_column("ingredients", "is_allergen_verified")
    op.drop_column("ingredients", "allergen_source_note")
    op.drop_column("ingredients", "category")

    postgresql.ENUM(name="ingredient_category").drop(op.get_bind(), checkfirst=True)
