import pytest

from app.image_validation import ImageValidationError, validate_image


@pytest.mark.parametrize(
    ("mime", "payload"),
    [
        ("image/jpeg", b"\\xff\\xd8\\xff" + b"jpeg-data"),
        ("image/png", b"\\x89PNG\\r\\n\\x1a\\n" + b"png-data"),
        ("image/webp", b"RIFF" + b"1234" + b"WEBP" + b"webp-data"),
        ("image/gif", b"GIF89a" + b"gif-data"),
    ],
)
def test_accepts_supported_image_signatures(mime, payload):
    assert validate_image(payload, mime) == payload


def test_rejects_empty_image():
    with pytest.raises(ImageValidationError) as error:
        validate_image(b"", "image/jpeg")
    assert error.value.status_code == 400


def test_rejects_unsupported_mime():
    with pytest.raises(ImageValidationError) as error:
        validate_image(b"data", "image/svg+xml")
    assert error.value.status_code == 415


def test_rejects_mismatched_signature():
    with pytest.raises(ImageValidationError) as error:
        validate_image(b"not-a-png", "image/png")
    assert error.value.status_code == 415


def test_rejects_oversized_image():
    with pytest.raises(ImageValidationError) as error:
        validate_image(b"\\xff\\xd8\\xff" + b"x" * 8, "image/jpeg", max_bytes=8)
    assert error.value.status_code == 413
