import os
import secrets
from functools import lru_cache
from typing import Any

import torch
from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from transformers import AutoModelForCausalLM, AutoTokenizer

MODEL_ID = os.getenv("PODOLSKY_MODEL_ID", "Qwen/Qwen2.5-0.5B-Instruct")
API_TOKEN = os.getenv("PODOLSKY_API_TOKEN", "")
MAX_NEW_TOKENS = int(os.getenv("PODOLSKY_MAX_NEW_TOKENS", "512"))\nMAX_IMAGE_BYTES = 8 * 1024 * 1024\nALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp", "image/gif"}

app = FastAPI(title="PODOLSKY Inference API", version="0.1.0")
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
    temperature: float = Field(default=0.5, ge=0.0, le=1.5)
    max_tokens: int = Field(default=512, ge=1, le=1024)

@lru_cache(maxsize=1)
def load_model():
    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID)
    model = AutoModelForCausalLM.from_pretrained(
        MODEL_ID,
        torch_dtype=torch.float32,
        low_cpu_mem_usage=True,
    )
    model.eval()
    return tokenizer, model

def authenticate(authorization: str | None = Header(default=None)):
    if not API_TOKEN:
        raise HTTPException(status_code=503, detail="Inference API is not configured.")
    supplied = authorization.removeprefix("Bearer ").strip() if authorization else ""
    if not secrets.compare_digest(supplied, API_TOKEN):
        raise HTTPException(status_code=401, detail="Invalid API token.")

@app.get("/health")
def health():
    return {"status": "ok", "model": MODEL_ID}

@app.post("/v1/chat/completions", dependencies=[Depends(authenticate)])
def chat(request: ChatRequest) -> dict[str, Any]:
    if any(message.role not in {"system", "user", "assistant"} for message in request.messages):
        raise HTTPException(status_code=400, detail="Unsupported message role.")
    tokenizer, model = load_model()
    conversation = [{"role": m.role, "content": m.content} for m in request.messages]
    prompt = tokenizer.apply_chat_template(
        conversation,
        tokenize=False,
        add_generation_prompt=True,
    )
    inputs = tokenizer(prompt, return_tensors="pt")
    with torch.inference_mode():
        output = model.generate(
            **inputs,
            max_new_tokens=min(request.max_tokens, MAX_NEW_TOKENS),
            do_sample=request.temperature > 0,
            temperature=max(request.temperature, 0.01),
            pad_token_id=tokenizer.eos_token_id,
        )
    generated = output[0][inputs["input_ids"].shape[1]:]
    answer = tokenizer.decode(generated, skip_special_tokens=True).strip()
    return {
        "id": "podolsky-chat-completion",
        "object": "chat.completion",
        "model": request.model,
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
    if file.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(status_code=415, detail="Unsupported image type. Use JPEG, PNG, WEBP or GIF.")
    content = file.file.read(MAX_IMAGE_BYTES + 1)
    if not content:
        raise HTTPException(status_code=400, detail="The selected image is empty.")
    if len(content) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image exceeds the 8 MB limit.")
    signatures = {
        "image/jpeg": content.startswith(b"\xff\xd8\xff"),
        "image/png": content.startswith(b"\x89PNG\r\n\\x1a\n"),
        "image/webp": len(content) >= 12 and content[:4] == b"RIFF" and content[8:12] == b"WEBP",
        "image/gif": content.startswith((b"GIF87a", b"GIF89a")),
    }
    if not signatures.get(file.content_type, False):
        raise HTTPException(status_code=415, detail="Image content does not match its declared type.")
    try:
        from google.cloud import vision
        client = vision.ImageAnnotatorClient()
        response = client.web_detection(
            image=vision.Image(content=content),
            timeout=30,
        )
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
