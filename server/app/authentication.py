"""Small, independently testable bearer-token authentication helpers."""

import secrets


class AuthenticationConfigurationError(RuntimeError):
    pass


def verify_bearer_token(authorization: str | None, expected_token: str) -> bool:
    if not expected_token:
        raise AuthenticationConfigurationError("Inference API is not configured.")
    if not authorization:
        return False

    # RFC 6750 uses the HTTP authentication scheme; scheme matching is
    # case-insensitive, while the token itself remains case-sensitive.
    scheme, separator, credentials = authorization.partition(" ")
    if not separator or scheme.casefold() != "bearer":
        return False
    supplied = credentials.strip()
    if not supplied or any(character.isspace() for character in supplied):
        return False
    return secrets.compare_digest(supplied, expected_token)
