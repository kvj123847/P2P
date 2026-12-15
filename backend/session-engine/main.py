"""
App entrypoint. Run with:
    uvicorn session-engine.main:app --reload --port 8001
(from the repo root, with session-engine's parent on PYTHONPATH — or `cd
session-engine && uvicorn main:app --reload`).
"""
from __future__ import annotations


from fastapi import FastAPI, WebSocket
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from api import chat, notifications, sessions, video
from core.config import settings
from core.errors import SessionEngineError
from deps import get_chat_manager
from websocket.gateway import chat_websocket_endpoint


app = FastAPI(
    title="Peer-to-Peer Learning App — Session Engine (Person 2)",
    version="0.1.0",
)

origins = list(settings.allowed_origins)
if not origins and settings.environment != "production":
    origins = [
        f"http://{host}:{port}"
        for host in ("localhost", "127.0.0.1")
        for port in (3000, 3001, 3002)
    ]
if origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

app.include_router(sessions.router)
app.include_router(video.router)
app.include_router(chat.router)
app.include_router(notifications.router)


@app.exception_handler(SessionEngineError)
async def handle_session_engine_error(request, exc: SessionEngineError):
    """Shared error envelope (status code + typed error code + safe
    message), per Section 19."""
    return JSONResponse(status_code=exc.http_status, content=exc.to_envelope())


@app.websocket("/ws/conversations/{conversation_id}")
async def ws_conversation(websocket: WebSocket, conversation_id: str, token: str, last_received_message_id: str | None = None):
    await chat_websocket_endpoint(
        websocket,
        conversation_id,
        token,
        get_chat_manager(),
        last_received_message_id=last_received_message_id,
    )


@app.get("/health")
async def health():
    return {"status": "ok", "service": "session-engine", "environment": settings.environment}


@app.get("/livez")
async def livez():
    return {"status": "alive", "service": "session-engine"}


@app.get("/readyz")
async def readyz():
    has_p1_config = bool(settings.p1_base_url and settings.p1_service_token)
    status_code = 200 if has_p1_config else 503
    payload = {
        "status": "ready" if has_p1_config else "not_ready",
        "service": "session-engine",
        "p1_configured": has_p1_config,
    }
    return JSONResponse(status_code=status_code, content=payload)
