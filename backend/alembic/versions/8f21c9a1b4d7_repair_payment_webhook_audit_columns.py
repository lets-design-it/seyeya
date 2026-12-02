"""repair payment webhook audit columns

Revision ID: 8f21c9a1b4d7
Revises: c41d7a52f301
Create Date: 2026-12-02
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect

revision: str = "8f21c9a1b4d7"
down_revision: Union[str, None] = "c41d7a52f301"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = inspect(bind)

    if "payment_webhook_events" not in inspector.get_table_names():
        op.create_table(
            "payment_webhook_events",
            sa.Column("id", sa.Integer(), nullable=False),
            sa.Column("provider", sa.String(length=50), nullable=False, server_default="seyeya_pay"),
            sa.Column("event_reference", sa.String(length=150), nullable=False),
            sa.Column("event_type", sa.String(length=80), nullable=False),
            sa.Column("payload", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
            sa.Column("raw_payload", sa.Text(), nullable=True),
            sa.Column("headers", sa.JSON(), nullable=True),
            sa.Column("external_id", sa.String(length=150), nullable=True),
            sa.Column("status", sa.String(length=30), nullable=True),
            sa.Column("signature_verified", sa.Boolean(), nullable=False, server_default=sa.text("false")),
            sa.Column("signature_valid", sa.Boolean(), nullable=False, server_default=sa.text("false")),
            sa.Column("http_response_code", sa.Integer(), nullable=True),
            sa.Column("processing_error", sa.Text(), nullable=True),
            sa.Column("processing_status", sa.String(length=30), nullable=False, server_default="received"),
            sa.Column("received_at", sa.DateTime(), nullable=False, server_default=sa.func.now()),
            sa.Column("processed_at", sa.DateTime(), nullable=True),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("provider", "event_reference", name="uq_payment_webhook_provider_event"),
        )
        return

    columns = {column["name"] for column in inspector.get_columns("payment_webhook_events")}

    repair_columns = {
        "raw_payload": sa.Column("raw_payload", sa.Text(), nullable=True),
        "headers": sa.Column("headers", sa.JSON(), nullable=True),
        "external_id": sa.Column("external_id", sa.String(length=150), nullable=True),
        "status": sa.Column("status", sa.String(length=30), nullable=True),
        "signature_valid": sa.Column("signature_valid", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        "http_response_code": sa.Column("http_response_code", sa.Integer(), nullable=True),
        "processing_error": sa.Column("processing_error", sa.Text(), nullable=True),
    }

    for name, column in repair_columns.items():
        if name not in columns:
            op.add_column("payment_webhook_events", column)


def downgrade() -> None:
    # This repair migration is intentionally non-destructive.
    pass
