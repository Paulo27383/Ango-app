"""Conservative pre-training scan for obvious secrets and direct identifiers.

This is a guardrail, not a complete privacy classifier or legal review.
"""
import re

_PATTERNS = {
    "email address": re.compile(r"\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b", re.IGNORECASE),
    "API token": re.compile(
        r"\b(?:sk-[A-Za-z0-9]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|"
        r"github_pat_[A-Za-z0-9_]{20,}|AIza[0-9A-Za-z_-]{30,})\b"
    ),
    "private-key block": re.compile(
        r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"
    ),
}


def find_sensitive_markers(text: str) -> list[str]:
    """Return names of detected marker types without echoing the matched secret."""
    return [name for name, pattern in _PATTERNS.items() if pattern.search(text)]


def assert_no_sensitive_markers(text: str, *, context: str = "dataset text") -> None:
    found = find_sensitive_markers(text)
    if found:
        raise ValueError(
            f"{context} contains possible sensitive material: {', '.join(found)}. "
            "Remove it and review the source before training."
        )
