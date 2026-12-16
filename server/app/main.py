import os
from typing import Any, Literal

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from app.authentication import AuthenticationConfigurationError, verify_bearer_token
from app.brain_provider import (
    ChatMessage,
    GenerationOptions,
    ProviderUnavailable,
    build_provider,
)
from app.image_validation import ImageValidationError, validate_image
from app.memory import MemoryCandidate
from app.osint import OSINTAnalysisRequest, analyze_evidence
from app.sessions import SessionCreate, new_session_receipt

API_TOKEN = os.getenv("PODOLSKY_API_TOKEN", "")

app = FastAPI(title="PODOLSKY Cloud Brain API", version="0.3.0")
brain_provider = build_provider()
origins = [x.strip() for x in os.getenv("PODOLSKY_CORS_ORIGINS", "").split(",") if x.strip()]
if origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=False,
        allow_methods=["POST", "GET"],
        allow_headers=["Authorization", "Content-Type"],
    )


class Message(BaseModel):
    role: Literal["system", "user", "assistant"]
    content: str = Field(min_length=1, max_length=12000)


class WebSearchRequest(BaseModel):
    query: str = Field(min_length=2, max_length=300)
    max_results: int = Field(default=5, ge=1, le=10)


class LearningBatchRequest(BaseModel):
    examples: list[MemoryCandidate] = Field(min_length=10, max_length=100)


class ChatRequest(BaseModel):
    model: str = "podolsky"
    messages: list[Message] = Field(min_length=1, max_length=16)
    temperature: float = Field(default=0.5, ge=0.0, le=2.0)
    max_tokens: int = Field(default=128, ge=1, le=512)


def authenticate(authorization: str | None = Header(default=None)):
    try:
        valid = verify_bearer_token(authorization, API_TOKEN)
    except AuthenticationConfigurationError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    if not valid:
        raise HTTPException(status_code=401, detail="Invalid API token.")


@app.get("/health")
def health():
    provider_status = brain_provider.status()
    return {
        "api_status": "ok",
        "brain_status": "ready" if provider_status.ready else "unavailable",
        "provider_configured": provider_status.configured,
        "provider": provider_status.provider,
        "model_training": "skipped",
        "conversation_persistence": "disabled",
        "memory_persistence": "disabled",
        "web_search": "not_configured",
        "osint_analysis": "available_for_user_supplied_public_evidence",
        "reverse_image_search": "requires_external_provider_credentials",
    }


@app.post("/v1/sessions", dependencies=[Depends(authenticate)])
def create_session(request: SessionCreate):
    # The client receives an opaque ID; no conversation or profile data is stored.
    receipt = new_session_receipt()
    return {
        "session_id": receipt.session_id,
        "created_at": receipt.created_at.isoformat(),
        "persistence": receipt.persistence,
        "label": request.label,
    }


@app.post("/v1/chat/completions", dependencies=[Depends(authenticate)])
def chat(request: ChatRequest) -> dict[str, Any]:
    provider_status = brain_provider.status()
    if not provider_status.ready:
        raise HTTPException(
            status_code=503,
            detail="PODOLSKY cloud brain is unavailable: no inference provider is configured.",
        )
    try:
        answer = brain_provider.generate(
            [ChatMessage(role=item.role, content=item.content) for item in request.messages],
            GenerationOptions(
                temperature=request.temperature,
                max_tokens=request.max_tokens,
            ),
        )
    except ProviderUnavailable as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    except Exception as error:
        raise HTTPException(status_code=502, detail="The inference provider failed.") from error

    return {
        "id": "podolsky-chat-completion",
        "object": "chat.completion",
        "model": request.model,
        "choices": [{
            "index": 0,
            "message": {"role": "assistant", "content": answer},
            "finish_reason": "stop",
        }],
    }


@app.post("/v1/osint/analyze", dependencies=[Depends(authenticate)])
def analyze_osint(request: OSINTAnalysisRequest) -> dict[str, Any]:
    """Compare provenance and contradictions in public evidence supplied by the user."""
    return analyze_evidence(request.evidence)


@app.post("/v1/web/search", dependencies=[Depends(authenticate)])
def web_search(request: WebSearchRequest) -> dict[str, Any]:
    # Explicitly fail closed until a search provider is configured.
    raise HTTPException(
        status_code=503,
        detail="Web search is not configured. No search was performed.",
    )


@app.post("/v1/learning/candidates/validate", dependencies=[Depends(authenticate)])
def validate_learning_batch(request: LearningBatchRequest) -> dict[str, Any]:
    # Validate a consented batch without storing it or starting training.
    unique = {
        (item.content.strip().casefold(), item.source.strip().casefold())
        for item in request.examples
    }
    if len(unique) < 10:
        raise HTTPException(
            status_code=400,
            detail="At least 10 distinct consented examples are required.",
        )
    return {
        "received": len(request.examples),
        "distinct_examples": len(unique),
        "eligible_for_manual_review": True,
        "training_started": False,
        "persistence": "disabled",
        "note": "Validation only; no examples were stored or used for training.",
    }


@app.post("/v1/osint/reverse-image", dependencies=[Depends(authenticate)])
def reverse_image_search(
    file: UploadFile = File(...),
    consent: str = Form(...),
) -> dict[str, Any]:
    """Send one user-selected image to Google Cloud Vision only after explicit consent."""
    if consent.strip().lower() != "true":
        raise HTTPException(status_code=400, detail="Explicit image-upload consent is required.")
    content = file.file.read(8 * 1024 * 1024 + 1)
    try:
        validate_image(content, file.content_type or "")
    except ImageValidationError as error:
        raise HTTPException(status_code=error.status_code, detail=error.detail) from error
    try:
        from google.cloud import vision
        client = vision.ImageAnnotatorClient()
        response = client.web_detection(image=vision.Image(content=content), timeout=30)
    except Exception as error:
        raise HTTPException(status_code=502, detail="Reverse-image provider is unavailable or not configured.") from error
    if response.error.message:
        raise HTTPException(status_code=502, detail="The reverse-image provider could not process this image.")
    detection = response.web_detection

    def image_items(items):
        return [{"url": item.url, "score": getattr(item, "score", None)} for item in items if item.url]

    return {
        "provider": "Google Cloud Vision Web Detection",
        "full_matching_images": image_items(detection.full_matching_images),
        "partial_matching_images": image_items(detection.partial_matching_images),
        "visually_similar_images": image_items(detection.visually_similar_images),
        "pages_with_matching_images": [
            {"url": item.url, "page_title": item.page_title}
            for item in detection.pages_with_matching_images if item.url
        ],
        "web_entities": [
            {"description": item.description, "score": item.score}
            for item in detection.web_entities if item.description
        ],
        "retention": "PODOLSKY does not persist the uploaded image; multipart handling may temporarily buffer it until the request finishes.",
    }
