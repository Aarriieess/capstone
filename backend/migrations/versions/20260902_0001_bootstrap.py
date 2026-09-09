"""Bootstrap migration.

Revision ID: 20260902_0001
Revises: None
Create Date: 2026-09-02

This checkpoint establishes the migration strategy for the project foundation.
No schema objects are created yet because the C0 checkpoint only requires a
working migration framework before the core database models are added in C1.
"""

from __future__ import annotations

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = "20260902_0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    """Create the initial migration baseline.

    The Phase 1 foundation intentionally does not define application tables yet.
    This migration simply establishes an initial revision point for later C1 schema
    work and keeps the migration chain valid.
    """
    pass


def downgrade() -> None:
    """Remove the initial migration baseline.

    There are no persistent schema objects to undo at this stage.
    """
    pass
