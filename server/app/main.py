import os
from functools import lru_cache
from pathlib import Path
from typing import Any

import torch
from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from app.authentication import AuthenticationConfigurationError, verify_bearer_token
from app.brain import BrainConfig, ByteTokenizer, PodolskyDecoder
from app.image_validation import ImageValidationError, validate_image

API_TOKEN = os.getenv("PODOLSKY_API_TOKEN", "")
CHECKPOINT_PATH = Path(os.getenv("PODOLSKY_CHECKPOINT", "/app/artifacts/podolsky-scratch.pt"))
MAX_NEW_TOKENS = int(os.getenv("PODOLSKY_MAX_NEW_TOKENS", "128"))

app = FastAPI(title="PODOLSKY Own Neural Brain API", version="0.2.0")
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
    role: str
    content: str = Field(max_length=12000)


class ChatRequest(BaseModel):
    model: str = "podolsky"
    messages: list[Message] = Field(min_length=1, max_length=16)
    temperature: float = Field(default=0.5, ge=0.0, le=2.0)
    max_tokens: int = Field(default=128, ge=1, le=512)
    top_k: int = Field(default=40, ge=0, le=259)
    repetition_penalty: float = Field(default=1.1, ge=0.5, le=4.0)


def authenticate(authorization: str | None = Header(default=None)):
    try:
        valid = verify_bearer_token(authorization, API_TOKEN)
    except AuthenticationConfigurationError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    if not valid:
        raise HTTPException(status_code=401, detail="Invalid API token.")


@lru_cache(maxsize=1)
def load_brain(checkpoint_path: str):
    checkpoint = torch.load(checkpoint_path, map_location="cpu", weights_only=True)
    if checkpoint.get("format") != "podolsky-scratch-v1":
        raise RuntimeError("Unsupported PODOLSKY checkpoint format.")
    metadata = checkpoint.get("metadata", {})
    if metadata.get("initialization") != "random" or metadata.get("pretrained_weights") is not False:
        raise RuntimeError("Checkpoint does not prove random initialization without pretrained weights.")
    config = BrainConfig(**checkpoint["config"])
    model = PodolskyDecoder(config)
    model.load_state_dict(checkpoint["state_dict"], strict=True)
    model.eval()
    return ByteTokenizer(), model


@app.get("/health")
def health():
    ready = CHECKPOINT_PATH.is_file()
    return {
        "status": "ok" if ready else "brain_not_trained",
        "brain": "podolsky-scratch-v1",
        "checkpoint_ready": ready,
        "pretrained_model": False,
    }


@app.post("/v1/chat/completions", dependencies=[Depends(authenticate)])
def chat(request: ChatRequest) -> dict[str, Any]:
    if any(message.role not in {"system", "user", "assistant"} for message in request.messages):
        raise HTTPException(status_code=400, detail="Unsupported message role.")
    if not CHECKPOINT_PATH.is_file():
        raise HTTPException(status_code=503, detail="PODOLSKY own-brain checkpoint has not been trained yet.")
    try:
        tokenizer, model = load_brain(str(CHECKPOINT_PATH))
    except Exception as error:
        raise HTTPException(status_code=503, detail="PODOLSKY checkpoint could not be loaded safely.") from error

    conversation = "\n".join(
        f"{message.role.upper()}: {message.content.strip()}" for message in request.messages
    ) + "\nASSISTANT:"
    encoded_prompt = tokenizer.encode(conversation, add_bos=True)
    encoded_prompt = encoded_prompt[-model.config.max_seq_len:]
    input_ids = torch.tensor([encoded_prompt], dtype=torch.long)
    with torch.inference_mode():
        generated = model.generate(
            input_ids,
            max_new_tokens=min(request.max_tokens, MAX_NEW_TOKENS, model.config.max_seq_len),
            temperature=request.temperature,
            top_k=min(request.top_k, model.config.vocab_size),
            repetition_penalty=request.repetition_penalty,
        )
    answer = tokenizer.decode(generated[0, input_ids.shape[1]:].tolist()).strip()
    return {
        "id": "podolsky-chat-completion",
        "object": "chat.completion",
        "model": "podolsky-scratch-v1",
        "choices": [{"index": 0, "message": {"role": "assistant", "content": answer}, "finish_reason": "stop"}],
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
