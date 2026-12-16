"""Small, independently testable bearer-token authentication helpers."""

import secrets


class AuthenticationConfigurationError(RuntimeError):
    pass


def verify_bearer_token(authorization: str | None, expected_token: str) -> bool:
    if not expected_token:
        raise AuthenticationConfigurationError("Inference API is not configured.")
    if not authorization or not authorization.startswith("Bearer "):
        return False
    supplied = authorization[len("Bearer "):].strip()
    if not supplied:
        return False
    return secrets.compare_digest(supplied, expected_token)
