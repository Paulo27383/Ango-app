"""Strict validation for user-submitted image bytes before external OSINT lookup."""

MAX_IMAGE_BYTES = 8 * 1024 * 1024
ALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp", "image/gif"}

SIGNATURES = {
    "image/jpeg": lambda data: data.startswith(b"\\xff\\xd8\\xff"),
    "image/png": lambda data: data.startswith(b"\\x89PNG\\r\\n\\x1a\\n"),
    "image/webp": lambda data: len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP",
    "image/gif": lambda data: data.startswith((b"GIF87a", b"GIF89a")),
}


class ImageValidationError(ValueError):
    def __init__(self, status_code: int, detail: str):
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail


def validate_image(content: bytes, content_type: str, max_bytes: int = MAX_IMAGE_BYTES) -> bytes:
    if content_type not in ALLOWED_IMAGE_TYPES:
        raise ImageValidationError(415, "Unsupported image type. Use JPEG, PNG, WEBP or GIF.")
    if not content:
        raise ImageValidationError(400, "The selected image is empty.")
    if len(content) > max_bytes:
        raise ImageValidationError(413, "Image exceeds the 8 MB limit.")
    signature_check = SIGNATURES[content_type]
    if not signature_check(content):
        raise ImageValidationError(415, "Image content does not match its declared type.")
    return content
