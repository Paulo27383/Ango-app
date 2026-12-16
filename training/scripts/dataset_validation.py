"""Pure-Python validation for consented PODOLSKY supervised-training examples."""

import json
from pathlib import Path

from privacy_scan import assert_no_sensitive_markers

ALLOWED_ROLES = {"system", "user", "assistant"}


def load_approved_rows(path: Path, minimum_rows: int = 10) -> list[dict]:
    rows = []
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        try:
            row = json.loads(line)
        except json.JSONDecodeError as error:
            raise ValueError(f"Line {number}: invalid JSON") from error
        if not isinstance(row, dict):
            raise ValueError(f"Line {number}: each row must be a JSON object")
        meta = row.get("metadata", {})
        if not isinstance(meta, dict):
            raise ValueError(f"Line {number}: metadata must be an object")
        if meta.get("review_status") != "approved" or meta.get("consent") is not True:
            raise ValueError(f"Line {number}: explicit consent and approved review required")
        if not isinstance(meta.get("source"), str) or not meta["source"].strip():
            raise ValueError(f"Line {number}: source is required")
        if not isinstance(meta.get("license"), str) or not meta["license"].strip():
            raise ValueError(f"Line {number}: license declaration is required")
        if meta.get("license_verified") is not True:
            raise ValueError(f"Line {number}: verified right-to-train declaration is required")
        if not isinstance(meta.get("language"), str) or not meta["language"].strip():
            raise ValueError(f"Line {number}: language is required")
        messages = row.get("messages")
        if not isinstance(messages, list) or len(messages) < 2:
            raise ValueError(f"Line {number}: at least two messages are required")
        for message in messages:
            if not isinstance(message, dict) or message.get("role") not in ALLOWED_ROLES:
                raise ValueError(f"Line {number}: unsupported message role")
            if not isinstance(message.get("content"), str) or not message["content"].strip():
                raise ValueError(f"Line {number}: message content cannot be empty")
            assert_no_sensitive_markers(message["content"], context=f"line {number} message")
        if messages[-1]["role"] != "assistant":
            raise ValueError(f"Line {number}: conversation must end with assistant")
        rows.append({"messages": messages})
    if len(rows) < minimum_rows:
        raise ValueError(
            f"At least {minimum_rows} approved examples required; no training started."
        )
    return rows
