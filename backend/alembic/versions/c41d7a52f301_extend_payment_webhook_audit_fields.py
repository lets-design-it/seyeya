"""extend payment webhook audit fields

Revision ID: c41d7a52f301
Revises: 4b8d2c9fe2a1
Create Date: 2026-11-30
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = 'c41d7a52f301'
down_revision: Union[str, None] = '4b8d2c9fe2a1'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column('payment_webhook_events', sa.Column('raw_payload', sa.Text(), nullable=True))
    op.add_column('payment_webhook_events', sa.Column('headers', sa.JSON(), nullable=True))
    op.add_column('payment_webhook_events', sa.Column('external_id', sa.String(length=150), nullable=True))
    op.add_column('payment_webhook_events', sa.Column('status', sa.String(length=30), nullable=True))
    op.add_column('payment_webhook_events', sa.Column('signature_valid', sa.Boolean(), nullable=False, server_default=sa.text('false')))
    op.add_column('payment_webhook_events', sa.Column('http_response_code', sa.Integer(), nullable=True))
    op.add_column('payment_webhook_events', sa.Column('processing_error', sa.Text(), nullable=True))


def downgrade() -> None:
    op.drop_column('payment_webhook_events', 'processing_error')
    op.drop_column('payment_webhook_events', 'http_response_code')
    op.drop_column('payment_webhook_events', 'signature_valid')
    op.drop_column('payment_webhook_events', 'status')
    op.drop_column('payment_webhook_events', 'external_id')
    op.drop_column('payment_webhook_events', 'headers')
    op.drop_column('payment_webhook_events', 'raw_payload')
