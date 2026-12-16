import pytest

from app.authentication import AuthenticationConfigurationError, verify_bearer_token


@pytest.mark.parametrize("header", ["Bearer secret-token", "bearer secret-token", "BEARER secret-token"])
def test_accepts_correct_bearer_token_case_insensitive_scheme(header):
    assert verify_bearer_token(header, "secret-token")


@pytest.mark.parametrize(
    "header",
    [
        None,
        "",
        "secret-token",
        "Bearer",
        "Bearer ",
        "Bearer wrong-token",
        "Bearer secret-token extra",
        "Basic secret-token",
    ],
)
def test_rejects_missing_or_invalid_bearer_token(header):
    assert not verify_bearer_token(header, "secret-token")


def test_fails_closed_when_server_token_is_not_configured():
    with pytest.raises(AuthenticationConfigurationError):
        verify_bearer_token("Bearer any-token", "")
