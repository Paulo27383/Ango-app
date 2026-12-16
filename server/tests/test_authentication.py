import pytest

from app.authentication import AuthenticationConfigurationError, verify_bearer_token


def test_accepts_correct_bearer_token():
    assert verify_bearer_token("Bearer secret-token", "secret-token")


@pytest.mark.parametrize("header", [None, "", "secret-token", "Bearer wrong-token", "bearer secret-token"])
def test_rejects_missing_or_invalid_bearer_token(header):
    assert not verify_bearer_token(header, "secret-token")


def test_fails_closed_when_server_token_is_not_configured():
    with pytest.raises(AuthenticationConfigurationError):
        verify_bearer_token("Bearer any-token", "")
