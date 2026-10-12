"""schema_v3_baseline

Revision ID: 3535425e8adb
Revises: 
Create Date: 2026-10-09 15:35:15.831720

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

# revision identifiers, used by Alembic.
revision: str = '3535425e8adb'
down_revision: Union[str, Sequence[str], None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema to Schema v3 baseline."""
    # 1. Create all PostgreSQL ENUM types once
    allergen_type_enum = postgresql.ENUM(
        'FISH', 'SHELLFISH', 'PEANUT', 'EGG', 'SOY', 'WHEAT',
        name='allergen_type',
        create_type=False,
    )
    dietary_pattern_enum = postgresql.ENUM(
        'VEGETARIAN', 'VEGAN', 'HALAL',
        name='dietary_pattern',
        create_type=False,
    )
    nutrition_goal_enum = postgresql.ENUM(
        'BALANCED', 'HIGH_PROTEIN', 'LOW_SODIUM', 'LOW_FAT', 'LOW_SUGAR', 'LOW_CARB', 'HIGH_FIBER', 'LOW_CALORIE',
        name='nutrition_goal',
        create_type=False,
    )
    meal_type_enum = postgresql.ENUM(
        'BREAKFAST', 'LUNCH', 'DINNER', 'MERIENDA',
        name='meal_type',
        create_type=False,
    )
    recipe_category_enum = postgresql.ENUM(
        'CHICKEN', 'PORK', 'BEEF', 'SEAFOOD', 'VEGETABLE', 'NOODLES',
        name='recipe_category',
        create_type=False,
    )
    difficulty_enum = postgresql.ENUM(
        'EASY', 'MEDIUM', 'HARD',
        name='difficulty',
        create_type=False,
    )
    unit_enum = postgresql.ENUM(
        'G', 'KG', 'ML', 'L', 'PIECE',
        name='unit',
        create_type=False,
    )
    price_source_enum = postgresql.ENUM(
        'DA_SJDM_PUBLIC_MARKET', 'DA_REGION_3', 'SM_CITY_SJDM',
        name='price_source',
        create_type=False,
    )
    diet_flag_enum = postgresql.ENUM(
        'MEAT', 'PORK', 'FISH', 'SHELLFISH', 'EGG', 'DAIRY', 'HONEY', 'ALCOHOL',
        name='diet_flag',
        create_type=False,
    )

    allergen_type_enum.create(op.get_bind(), checkfirst=True)
    dietary_pattern_enum.create(op.get_bind(), checkfirst=True)
    nutrition_goal_enum.create(op.get_bind(), checkfirst=True)
    meal_type_enum.create(op.get_bind(), checkfirst=True)
    recipe_category_enum.create(op.get_bind(), checkfirst=True)
    difficulty_enum.create(op.get_bind(), checkfirst=True)
    unit_enum.create(op.get_bind(), checkfirst=True)
    price_source_enum.create(op.get_bind(), checkfirst=True)
    diet_flag_enum.create(op.get_bind(), checkfirst=True)

    # 2. Table 1: Users
    op.create_table(
        'users',
        sa.Column('user_id', sa.UUID(), nullable=False),
        sa.Column('email', sa.String(), nullable=False),
        sa.Column('password_hash', sa.String(), nullable=False),
        sa.Column('display_name', sa.String(), nullable=False),
        sa.Column('is_active', sa.Boolean(), server_default=sa.text('true'), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.PrimaryKeyConstraint('user_id'),
        sa.UniqueConstraint('email'),
    )

    # 3. Table 2: Refresh_Tokens (retaining V1 columns per Decision 2)
    op.create_table(
        'refresh_tokens',
        sa.Column('token_id', sa.UUID(), nullable=False),
        sa.Column('user_id', sa.UUID(), nullable=False),
        sa.Column('token_hash', sa.String(), nullable=False),
        sa.Column('token_family', sa.UUID(), nullable=False),
        sa.Column('is_revoked', sa.Boolean(), nullable=False),
        sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(['user_id'], ['users.user_id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('token_id'),
        sa.UniqueConstraint('token_hash'),
    )
    op.create_index(op.f('ix_refresh_tokens_token_family'), 'refresh_tokens', ['token_family'], unique=False)
    op.create_index(op.f('ix_refresh_tokens_user_id'), 'refresh_tokens', ['user_id'], unique=False)

    # 4. Table 3: User_Preferences
    op.create_table(
        'user_preferences',
        sa.Column('user_id', sa.UUID(), nullable=False),
        sa.Column('dietary_pattern', postgresql.ARRAY(dietary_pattern_enum), nullable=True),
        sa.Column('allergy', postgresql.ARRAY(allergen_type_enum), nullable=True),
        sa.Column('nutrition_goal', nutrition_goal_enum, nullable=True),
        sa.ForeignKeyConstraint(['user_id'], ['users.user_id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('user_id'),
    )

    # 5. Table 4: Ingredients
    op.create_table(
        'ingredients',
        sa.Column('ingredient_id', sa.BigInteger(), autoincrement=True, nullable=False),
        sa.Column('name', sa.String(), nullable=False),
        sa.Column('is_active', sa.Boolean(), server_default=sa.text('true'), nullable=False),
        sa.Column('allergy', postgresql.ARRAY(allergen_type_enum), nullable=True),
        sa.Column('diet_flag', postgresql.ARRAY(diet_flag_enum), nullable=True),
        sa.PrimaryKeyConstraint('ingredient_id'),
        sa.UniqueConstraint('name'),
    )

    # 6. Table 5: Ingredient_Detection_Labels
    op.create_table(
        'ingredient_detection_labels',
        sa.Column('detection_label_id', sa.BigInteger(), autoincrement=True, nullable=False),
        sa.Column('ingredient_id', sa.BigInteger(), nullable=False),
        sa.Column('label', sa.String(), nullable=False),
        sa.ForeignKeyConstraint(['ingredient_id'], ['ingredients.ingredient_id'], ),
        sa.PrimaryKeyConstraint('detection_label_id'),
        sa.UniqueConstraint('label'),
    )

    # 7. Table 6: Recipes
    op.create_table(
        'recipes',
        sa.Column('recipe_id', sa.BigInteger(), autoincrement=True, nullable=False),
        sa.Column('name', sa.String(), nullable=False),
        sa.Column('description', sa.Text(), nullable=True),
        sa.Column('servings', sa.Integer(), nullable=False),
        sa.Column('instructions', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column('meal_type', postgresql.ARRAY(meal_type_enum), nullable=False),
        sa.Column('category', recipe_category_enum, nullable=False),
        sa.Column('difficulty', difficulty_enum, nullable=False),
        sa.Column('cook_time_minutes', sa.Integer(), nullable=False),
        sa.Column('dietary_pattern', postgresql.ARRAY(dietary_pattern_enum), server_default='{}', nullable=False),
        sa.Column('allergy', postgresql.ARRAY(allergen_type_enum), server_default='{}', nullable=False),
        sa.Column('is_active', sa.Boolean(), server_default=sa.text('true'), nullable=False),
        sa.CheckConstraint('servings > 0', name='ck_recipes_servings_positive'),
        sa.PrimaryKeyConstraint('recipe_id'),
        sa.UniqueConstraint('name'),
    )

    # 8. Table 7: Recipe_Ingredients
    op.create_table(
        'recipe_ingredients',
        sa.Column('recipe_ingredient_id', sa.BigInteger(), autoincrement=True, nullable=False),
        sa.Column('recipe_id', sa.BigInteger(), nullable=False),
        sa.Column('ingredient_id', sa.BigInteger(), nullable=False),
        sa.Column('is_core_ingredient', sa.Boolean(), nullable=False),
        sa.Column('quantity', sa.Numeric(precision=10, scale=2), nullable=True),
        sa.Column('unit', unit_enum, nullable=True),
        sa.Column('note', sa.Text(), nullable=True),
        sa.ForeignKeyConstraint(['ingredient_id'], ['ingredients.ingredient_id'], ),
        sa.ForeignKeyConstraint(['recipe_id'], ['recipes.recipe_id'], ),
        sa.PrimaryKeyConstraint('recipe_ingredient_id'),
        sa.UniqueConstraint('recipe_id', 'ingredient_id', name='uq_recipe_ingredients_recipe_ingredient'),
    )

    # 9. Table 8: Substitutes
    op.create_table(
        'substitutes',
        sa.Column('substitute_id', sa.BigInteger(), autoincrement=True, nullable=False),
        sa.Column('recipe_ingredient_id', sa.BigInteger(), nullable=False),
        sa.Column('substitute_ingredient_id', sa.BigInteger(), nullable=False),
        sa.Column('quantity', sa.Numeric(precision=10, scale=2), nullable=True),
        sa.Column('unit', unit_enum, nullable=True),
        sa.Column('note', sa.Text(), nullable=True),
        sa.Column('is_active', sa.Boolean(), server_default=sa.text('true'), nullable=False),
        sa.ForeignKeyConstraint(['recipe_ingredient_id'], ['recipe_ingredients.recipe_ingredient_id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['substitute_ingredient_id'], ['ingredients.ingredient_id'], ),
        sa.PrimaryKeyConstraint('substitute_id'),
        sa.UniqueConstraint('recipe_ingredient_id', 'substitute_ingredient_id', name='uq_substitutes_recipe_ingredient_substitute'),
    )

    # 10. Table 9: Recipe_Nutrition
    op.create_table(
        'recipe_nutrition',
        sa.Column('recipe_id', sa.BigInteger(), nullable=False),
        sa.Column('calories', sa.Numeric(precision=7, scale=2), nullable=False),
        sa.Column('protein_g', sa.Numeric(precision=7, scale=2), nullable=False),
        sa.Column('carbohydrates_g', sa.Numeric(precision=7, scale=2), nullable=False),
        sa.Column('fat_g', sa.Numeric(precision=7, scale=2), nullable=False),
        sa.Column('fiber_g', sa.Numeric(precision=7, scale=2), nullable=False),
        sa.Column('sugar_g', sa.Numeric(precision=7, scale=2), nullable=False),
        sa.Column('sodium_mg', sa.Numeric(precision=8, scale=2), nullable=False),
        sa.Column('is_estimate', sa.Boolean(), server_default=sa.text('true'), nullable=False),
        sa.Column('source', sa.String(), nullable=False),
        sa.Column('source_note', sa.Text(), nullable=True),
        sa.ForeignKeyConstraint(['recipe_id'], ['recipes.recipe_id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('recipe_id'),
    )

    # 11. Table 10: Recipe_Videos
    op.create_table(
        'recipe_videos',
        sa.Column('recipe_id', sa.BigInteger(), nullable=False),
        sa.Column('youtube_video_id', sa.String(length=11), nullable=False),
        sa.Column('video_url', sa.String(), nullable=False),
        sa.Column('thumbnail_url', sa.String(), nullable=False),
        sa.Column('channel_name', sa.String(length=100), nullable=False),
        sa.Column('video_title', sa.String(length=200), nullable=False),
        sa.Column('accessed_on', sa.Date(), nullable=False),
        sa.ForeignKeyConstraint(['recipe_id'], ['recipes.recipe_id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('recipe_id'),
    )

    # 12. Table 11: Ingredient_Prices
    op.create_table(
        'ingredient_prices',
        sa.Column('ingredient_price_id', sa.BigInteger(), autoincrement=True, nullable=False),
        sa.Column('ingredient_id', sa.BigInteger(), nullable=False),
        sa.Column('source', price_source_enum, nullable=False),
        sa.Column('amount', sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column('unit', unit_enum, nullable=False),
        sa.Column('price', sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column('price_date', sa.Date(), nullable=False),
        sa.Column('is_active', sa.Boolean(), server_default=sa.text('true'), nullable=False),
        sa.Column('source_note', sa.Text(), nullable=True),
        sa.CheckConstraint('amount > 0', name='ck_ingredient_prices_amount_positive'),
        sa.CheckConstraint('price > 0', name='ck_ingredient_prices_price_positive'),
        sa.ForeignKeyConstraint(['ingredient_id'], ['ingredients.ingredient_id'], ),
        sa.PrimaryKeyConstraint('ingredient_price_id'),
        sa.UniqueConstraint('ingredient_id', 'source', 'amount', 'unit', name='uq_ingredient_prices_ingredient_source_amount_unit'),
    )


def downgrade() -> None:
    """Downgrade schema from Schema v3 baseline."""
    # 1. Drop all 11 tables in reverse dependency order
    op.drop_table('ingredient_prices')
    op.drop_table('recipe_videos')
    op.drop_table('recipe_nutrition')
    op.drop_table('substitutes')
    op.drop_table('recipe_ingredients')
    op.drop_table('recipes')
    op.drop_table('ingredient_detection_labels')
    op.drop_table('ingredients')
    op.drop_table('user_preferences')
    op.drop_index(op.f('ix_refresh_tokens_user_id'), table_name='refresh_tokens')
    op.drop_index(op.f('ix_refresh_tokens_token_family'), table_name='refresh_tokens')
    op.drop_table('refresh_tokens')
    op.drop_table('users')

    # 2. Drop all 9 PostgreSQL ENUM types so second upgrade works cleanly
    postgresql.ENUM(name='diet_flag').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='price_source').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='unit').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='difficulty').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='recipe_category').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='meal_type').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='nutrition_goal').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='dietary_pattern').drop(op.get_bind(), checkfirst=True)
    postgresql.ENUM(name='allergen_type').drop(op.get_bind(), checkfirst=True)
