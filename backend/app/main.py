from __future__ import annotations

import base64
import binascii
import json
import logging
from contextlib import asynccontextmanager

import cv2
import numpy as np
from fastapi import FastAPI, WebSocket, WebSocketDisconnect, status
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.core.logging_config import configure_logging
from app.models.schemas import DistressResult, HealthResponse
from app.services.inference_engine import InferenceEngine

configure_logging()
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.inference_engine = InferenceEngine()
    logger.info("Inference engine initialized with RAM-only frame processing")
    try:
        yield
    finally:
        app.state.inference_engine.close()
        logger.info("Inference engine closed")


app = FastAPI(title=settings.app_name, version="0.1.0", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=list(settings.cors_origins),
    allow_credentials=False,
    allow_methods=["GET"],
    allow_headers=["*"],
)


@app.get("/health", response_model=HealthResponse)
async def health() -> HealthResponse:
    return HealthResponse(
        service=settings.app_name,
        status="ok",
        media_persistence="disabled",
    )


@app.websocket("/ws/stream")
async def stream(websocket: WebSocket) -> None:
    await websocket.accept()
    logger.info("WebSocket stream connected")
    try:
        while True:
            frame_bytes = await _receive_frame(websocket)
            if frame_bytes is None:
                await websocket.send_json(_safe_result("invalid_frame").model_dump())
                continue

            if len(frame_bytes) > settings.websocket_max_frame_bytes:
                await websocket.send_json(_safe_result("invalid_frame").model_dump())
                continue

            result = websocket.app.state.inference_engine.analyze_frame(frame_bytes)
            await websocket.send_json(result.model_dump())
    except WebSocketDisconnect:
        logger.info("WebSocket stream disconnected")
    except Exception:
        logger.exception("WebSocket stream failed")
        await websocket.close(code=status.WS_1011_INTERNAL_ERROR)


@app.websocket("/ws/analyze")
async def analyze(websocket: WebSocket) -> None:
    await websocket.accept()
    logger.info("WebSocket analyze stream connected")
    synthetic_tick = 0
    try:
        while True:
            payload = await _receive_analyze_payload(websocket)
            if payload is None:
                await websocket.send_json(_safe_result("invalid_frame").model_dump())
                continue

            if isinstance(payload, dict):
                message_type = payload.get("type")
                if message_type == "config_update":
                    _apply_config(websocket, payload)
                    continue
                if message_type == "mock_frame":
                    synthetic_tick += 1
                    result = websocket.app.state.inference_engine.synthetic_result(
                        synthetic_tick
                    )
                    await websocket.send_json(result.model_dump())
                    continue

                await websocket.send_json(_safe_result("invalid_frame").model_dump())
                continue

            frame_bytes = payload
            if frame_bytes is None or len(frame_bytes) > settings.websocket_max_frame_bytes:
                await websocket.send_json(_safe_result("invalid_frame").model_dump())
                continue

            image = _decode_jpeg_image(frame_bytes)
            if image is None:
                await websocket.send_json(_safe_result("invalid_frame").model_dump())
                continue

            result = websocket.app.state.inference_engine.analyze_image(image)
            await websocket.send_json(result.model_dump())
    except WebSocketDisconnect:
        logger.info("WebSocket analyze stream disconnected")
    except Exception:
        logger.exception("WebSocket analyze stream failed")
        await websocket.close(code=status.WS_1011_INTERNAL_ERROR)


async def _receive_analyze_payload(websocket: WebSocket) -> bytes | dict | None:
    message = await websocket.receive()
    if message.get("type") == "websocket.disconnect":
        raise WebSocketDisconnect
    if "bytes" in message and message["bytes"] is not None:
        payload = message["bytes"]
        if payload.startswith(b"\xff\xd8"):
            return payload
        try:
            decoded = payload.decode("utf-8")
        except UnicodeDecodeError:
            return None
        return _decode_control_or_base64(decoded)
    if "text" in message and message["text"] is not None:
        return _decode_control_or_base64(message["text"])
    return None


def _decode_control_or_base64(payload: str) -> bytes | dict | None:
    stripped = payload.strip()
    if stripped.startswith("{"):
        try:
            parsed = json.loads(stripped)
        except json.JSONDecodeError:
            logger.warning("Rejected invalid JSON control message")
            return None
        return parsed if isinstance(parsed, dict) else None
    return _decode_base64_frame(stripped)


def _apply_config(websocket: WebSocket, payload: dict) -> None:
    websocket.app.state.inference_engine.update_config(
        micro_mimic_gain=_optional_float(payload.get("micro_mimic_gain")),
        alarm_threshold=_optional_int(payload.get("alarm_threshold")),
        frame_sampling_fps=_optional_int(payload.get("frame_sampling_fps")),
    )


def _optional_float(value: object) -> float | None:
    if isinstance(value, (int, float)):
        return float(value)
    return None


def _optional_int(value: object) -> int | None:
    if isinstance(value, (int, float)):
        return int(value)
    return None


async def _receive_frame(websocket: WebSocket) -> bytes | None:
    message = await websocket.receive()
    if message.get("type") == "websocket.disconnect":
        raise WebSocketDisconnect
    if "bytes" in message and message["bytes"] is not None:
        payload = message["bytes"]
        if payload.startswith(b"\xff\xd8"):
            return payload
        try:
            return _decode_base64_frame(payload.decode("ascii"))
        except UnicodeDecodeError:
            return None
    if "text" in message and message["text"] is not None:
        return _decode_base64_frame(message["text"])
    return None


def _decode_base64_frame(payload: str) -> bytes | None:
    encoded = payload.split(",", maxsplit=1)[-1].strip()
    try:
        return base64.b64decode(encoded, validate=True)
    except (binascii.Error, ValueError):
        logger.warning("Rejected invalid base64 frame")
        return None


def _decode_jpeg_image(frame_bytes: bytes) -> np.ndarray | None:
    try:
        buffer = np.frombuffer(frame_bytes, dtype=np.uint8)
        if buffer.size == 0:
            return None
        return cv2.imdecode(buffer, cv2.IMREAD_COLOR)
    except cv2.error:
        logger.warning("Rejected undecodable JPEG frame")
        return None


def _safe_result(status_text: str) -> DistressResult:
    safe_status = status_text if status_text in {"invalid_frame", "error"} else "error"
    return DistressResult(
        distress_score=0,
        bpm=0,
        event=None,
        bounding_box={
            "x": 0,
            "y": 0,
            "width": 0,
            "height": 0,
            "center_x": 0,
            "center_y": 0,
        },
        landmarks=[],
        active_au=[],
        status=safe_status,
    )
