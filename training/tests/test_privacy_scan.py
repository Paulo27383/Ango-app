import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from privacy_scan import assert_no_sensitive_markers, find_sensitive_markers


def test_detects_email_without_echoing_value():
    assert find_sensitive_markers("Contact pessoa@example.org") == ["email address"]


def test_detects_common_api_token_prefix():
    assert "API token" in find_sensitive_markers("token sk-1234567890abcdef1234567890abcdef")


def test_detects_private_key_marker():
    assert "private-key block" in find_sensitive_markers("-----BEGIN PRIVATE KEY-----")


def test_allows_normal_portuguese_text():
    assert_no_sensitive_markers("A PODOLSKY aprende com exemplos aprovados em português de Angola.")


def test_rejects_sensitive_text_without_disclosing_it():
    secret = "pessoa@example.org"
    with pytest.raises(ValueError, match="email address") as error:
        assert_no_sensitive_markers(f"Texto com {secret}")
    assert secret not in str(error.value)
