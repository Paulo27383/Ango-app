"""Session request/response contracts. This module does not persist conversations."""
from datetime import datetime, timezone
from uuid import uuid4

from pydantic import BaseModel, Field


class SessionCreate(BaseModel):
    label: str | None = Field(default=None, max_length=80)


class SessionReceipt(BaseModel):
    session_id: str
    created_at: datetime
    persistence: str = "none"


def new_session_receipt() -> SessionReceipt:
    return SessionReceipt(
        session_id=str(uuid4()),
        created_at=datetime.now(timezone.utc),
        persistence="none",
    )
