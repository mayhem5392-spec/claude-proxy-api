#!/usr/bin/env python3
import json
import os
import time
import subprocess
import tempfile
from typing import Optional, List
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import StreamingResponse, JSONResponse
from pydantic import BaseModel
import uvicorn
from dotenv import load_dotenv

# Load environment variables
load_dotenv()

# API Secret Key from environment
API_SECRET = os.getenv("API_SECRET", "CHANGE_ME_TO_SECURE_KEY")

app = FastAPI(title="Claude Proxy API", version="1.0.0")

def check_auth(request: Request) -> bool:
    """Проверка API ключа из заголовка Authorization"""
    auth = request.headers.get("Authorization", "")
    if not auth.startswith("Bearer "):
        return False
    return auth[7:] == API_SECRET

class Message(BaseModel):
    role: str
    content: str

class ChatCompletionRequest(BaseModel):
    model: Optional[str] = "claude-sonnet-4"
    messages: List[Message]
    temperature: Optional[float] = 1.0
    max_tokens: Optional[int] = 4096
    stream: Optional[bool] = False

class SimpleRequest(BaseModel):
    message: str
    model: Optional[str] = "claude-sonnet-4"
    max_tokens: Optional[int] = 4096

@app.get("/")
async def root():
    return {
        "status": "ok",
        "service": "Claude Proxy API (via Claude Code CLI)",
        "endpoints": {
            "/v1/chat/completions": "OpenAI-compatible chat completions",
            "/api/simple": "Simple message endpoint",
            "/health": "Health check"
        }
    }

@app.get("/health")
async def health():
    return {"status": "healthy", "service": "claude-proxy"}

def call_claude_cli(prompt: str) -> str:
    """Вызов Claude через CLI"""
    try:
        # Вызываем claude-code CLI с --print для non-interactive режима
        result = subprocess.run(
            ['claude-code', '--print', '--output-format', 'text', prompt],
            capture_output=True,
            text=True,
            timeout=120,
            env={**os.environ, 'HOME': '/root'},
            cwd='/root'
        )

        if result.returncode != 0:
            raise Exception(f"CLI error: {result.stderr}")

        return result.stdout.strip()

    except subprocess.TimeoutExpired:
        raise Exception("Request timeout")
    except Exception as e:
        raise Exception(f"Claude CLI error: {str(e)}")

@app.post("/api/simple")
async def simple_chat(body: SimpleRequest, request: Request):
    """Простой endpoint для тестирования"""
    if not check_auth(request):
        raise HTTPException(status_code=401, detail="Unauthorized")

    try:
        response_text = call_claude_cli(body.message)

        return {
            "response": response_text,
            "model": body.model
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/v1/chat/completions")
async def chat_completions(body: ChatCompletionRequest, request: Request):
    """OpenAI-совместимый endpoint для chat completions"""
    if not check_auth(request):
        raise HTTPException(status_code=401, detail="Unauthorized")

    try:
        # Собираем все сообщения в один промпт
        full_prompt = ""
        for msg in body.messages:
            if msg.role == "system":
                full_prompt += f"System: {msg.content}\n\n"
            elif msg.role == "user":
                full_prompt += f"User: {msg.content}\n\n"
            elif msg.role == "assistant":
                full_prompt += f"Assistant: {msg.content}\n\n"

        # Вызываем Claude CLI
        response_text = call_claude_cli(full_prompt.strip())

        # Конвертация в OpenAI формат
        openai_response = {
            "id": f"chatcmpl-{int(time.time())}",
            "object": "chat.completion",
            "created": int(time.time()),
            "model": body.model,
            "choices": [{
                "index": 0,
                "message": {
                    "role": "assistant",
                    "content": response_text
                },
                "finish_reason": "stop"
            }],
            "usage": {
                "prompt_tokens": len(full_prompt.split()),
                "completion_tokens": len(response_text.split()),
                "total_tokens": len(full_prompt.split()) + len(response_text.split())
            }
        }

        return JSONResponse(content=openai_response)

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=80)
