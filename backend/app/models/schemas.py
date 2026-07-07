from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field


class LandmarkPoint(BaseModel):
    x: float = Field(ge=0.0, le=1.0)
    y: float = Field(ge=0.0, le=1.0)
    z: float = 0.0


class BoundingBox(BaseModel):
    x: float = Field(ge=0.0, le=1.0)
    y: float = Field(ge=0.0, le=1.0)
    width: float = Field(ge=0.0, le=1.0)
    height: float = Field(ge=0.0, le=1.0)
    center_x: float = Field(ge=0.0, le=1.0)
    center_y: float = Field(ge=0.0, le=1.0)


class DistressResult(BaseModel):
    distress_score: int = Field(ge=0, le=100)
    bpm: int = Field(default=0, ge=0, le=240)
    event: str | None = None
    bounding_box: BoundingBox
    landmarks: list[LandmarkPoint]
    active_au: list[str]
    status: Literal["ok", "no_face", "invalid_frame", "error"] = "ok"


class HealthResponse(BaseModel):
    service: str
    status: Literal["ok"]
    media_persistence: Literal["disabled"]
