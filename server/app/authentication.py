"""Small, independently testable bearer-token authentication helpers."""

import secrets


class AuthenticationConfigurationError(RuntimeError):
    pass


def verify_bearer_token(authorization: str | None, expected_token: str) -> bool:
    if not expected_token:
        raise AuthenticationConfigurationError("Inference API is not configured.")
    supplied = authorization.removeprefix("Bearer ").strip() if authorization else ""
    return secrets.compare_digest(supplied, expected_token)
