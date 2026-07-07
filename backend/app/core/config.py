from __future__ import annotations

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    app_name: str = "CradleAegis AI"
    environment: str = os.getenv("CRADLEAEGIS_ENV", "development")
    websocket_max_frame_bytes: int = int(
        os.getenv("CRADLEAEGIS_MAX_FRAME_BYTES", str(6 * 1024 * 1024))
    )
    cors_origins: tuple[str, ...] = (
        "http://localhost",
        "http://127.0.0.1",
        "http://localhost:3000",
        "http://127.0.0.1:3000",
    )


settings = Settings()
