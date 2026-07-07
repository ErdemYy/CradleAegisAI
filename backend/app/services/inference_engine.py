from __future__ import annotations

import logging
import math
import time
from collections import deque
from dataclasses import dataclass
from typing import Iterable, Sequence

import cv2
import mediapipe as mp
import numpy as np
from scipy import signal

from app.models.schemas import BoundingBox, DistressResult, LandmarkPoint

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class Point3D:
    x: float
    y: float
    z: float


@dataclass(frozen=True)
class NeonatalCalibration:
    brow_neutral: float = 1.08
    brow_distress_span: float = 0.16
    eye_neutral: float = 0.082
    eye_squeeze_span: float = 0.035
    nasolabial_neutral: float = 0.105
    nasolabial_span: float = 0.045
    mouth_open_neutral: float = 0.038
    mouth_open_span: float = 0.12
    mouth_width_neutral: float = 0.42
    mouth_width_span: float = 0.18


class InferenceEngine:
    """RAM-only MediaPipe Face Mesh inference for neonatal distress telemetry."""

    _RPPG_BUFFER_LIMIT = 90

    def __init__(self, calibration: NeonatalCalibration | None = None) -> None:
        self._calibration = calibration or NeonatalCalibration()
        self._micro_mimic_gain = 1.0
        self._alarm_threshold = 75
        self._frame_sampling_fps = 12
        self._rppg_buffer: deque[tuple[float, float]] = deque(
            maxlen=self._RPPG_BUFFER_LIMIT
        )
        self._last_bpm = 0
        self._last_au6 = 0.0
        self._mouth_open_since: float | None = None
        self._last_spasm_event_at = 0.0
        self._last_cry_event_at = 0.0
        self._face_mesh = mp.solutions.face_mesh.FaceMesh(
            static_image_mode=False,
            max_num_faces=1,
            refine_landmarks=True,
            min_detection_confidence=0.6,
            min_tracking_confidence=0.6,
        )

    def analyze_frame(self, frame_bytes: bytes) -> DistressResult:
        try:
            image = self._decode_frame(frame_bytes)
            if image is None:
                return self._empty_result("invalid_frame")

            return self.analyze_image(image)
        except (cv2.error, ValueError):
            logger.warning("Frame rejected during inference preprocessing")
            return self._empty_result("invalid_frame")
        except Exception:
            logger.exception("Inference failed")
            return self._empty_result("error")

    def analyze_image(self, image: np.ndarray) -> DistressResult:
        try:
            rgb_frame = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
            result = self._face_mesh.process(rgb_frame)
            if not result.multi_face_landmarks:
                return self._empty_result("no_face")

            landmarks = [
                Point3D(point.x, point.y, point.z)
                for point in result.multi_face_landmarks[0].landmark
            ]
            return self._score_landmarks(landmarks, image)
        except (cv2.error, ValueError):
            logger.warning("Image rejected during inference")
            return self._empty_result("invalid_frame")
        except Exception:
            logger.exception("Inference failed")
            return self._empty_result("error")

    def close(self) -> None:
        self._face_mesh.close()

    def update_config(
        self,
        *,
        micro_mimic_gain: float | None = None,
        alarm_threshold: int | None = None,
        frame_sampling_fps: int | None = None,
    ) -> None:
        if micro_mimic_gain is not None:
            self._micro_mimic_gain = max(0.0, min(2.0, micro_mimic_gain))
        if alarm_threshold is not None:
            self._alarm_threshold = max(1, min(100, alarm_threshold))
        if frame_sampling_fps is not None:
            self._frame_sampling_fps = max(1, min(30, frame_sampling_fps))

    def synthetic_result(self, tick: int) -> DistressResult:
        phase = tick / max(1, self._frame_sampling_fps)
        raw_score = 38 + (math.sin(phase * 1.7) * 18) + (math.sin(phase * 0.41) * 9)
        score = int(round(max(0, min(100, raw_score * self._micro_mimic_gain))))
        landmarks = self._synthetic_landmarks(phase)
        active_au = []
        if score >= 42:
            active_au.append("AU4")
        if score >= 54:
            active_au.append("AU6")
        if score >= 66:
            active_au.append("AU9/AU25")

        return DistressResult(
            distress_score=score,
            bpm=self._synthetic_bpm(phase),
            event=self._synthetic_event(score, synthetic_tick=tick),
            bounding_box=self._bounding_box(landmarks),
            landmarks=[
                LandmarkPoint(x=point.x, y=point.y, z=point.z) for point in landmarks
            ],
            active_au=active_au,
            status="ok",
        )

    @staticmethod
    def _decode_frame(frame_bytes: bytes) -> np.ndarray | None:
        frame_buffer = np.frombuffer(frame_bytes, dtype=np.uint8)
        if frame_buffer.size == 0:
            return None
        return cv2.imdecode(frame_buffer, cv2.IMREAD_COLOR)

    def _score_landmarks(
        self, landmarks: Sequence[Point3D], image: np.ndarray
    ) -> DistressResult:
        if len(landmarks) < 468:
            return self._empty_result("invalid_frame")

        interpupillary_distance = max(self._interpupillary_distance(landmarks), 1e-6)
        au4 = self._brow_furrow_intensity(landmarks, interpupillary_distance)
        au6 = self._eye_squeeze_intensity(landmarks, interpupillary_distance)
        au9_25 = self._nasolabial_mouth_intensity(landmarks, interpupillary_distance)
        mouth_open = self._mouth_open_intensity(landmarks, interpupillary_distance)

        distress = (0.36 * au4) + (0.34 * au6) + (0.30 * au9_25)
        synergy = max(0.0, min(au4, au6, au9_25) - 0.55) * 0.18
        base_score = self._clamp01(distress + synergy) * 100
        score = int(round(max(0, min(100, base_score * self._micro_mimic_gain))))

        active_au = []
        if au4 >= 0.4:
            active_au.append("AU4")
        if au6 >= 0.4:
            active_au.append("AU6")
        if au9_25 >= 0.4:
            active_au.append("AU9/AU25")

        bpm = self._update_rppg_estimate(image, landmarks)
        event = self._detect_smart_event(au6=au6, mouth_open=mouth_open)

        return DistressResult(
            distress_score=score,
            bpm=bpm,
            event=event,
            bounding_box=self._bounding_box(landmarks),
            landmarks=[
                LandmarkPoint(x=point.x, y=point.y, z=point.z) for point in landmarks
            ],
            active_au=active_au,
            status="ok",
        )

    @staticmethod
    def _bounding_box(landmarks: Sequence[Point3D]) -> BoundingBox:
        min_x = max(0.0, min(point.x for point in landmarks))
        max_x = min(1.0, max(point.x for point in landmarks))
        min_y = max(0.0, min(point.y for point in landmarks))
        max_y = min(1.0, max(point.y for point in landmarks))
        width = max(0.0, max_x - min_x)
        height = max(0.0, max_y - min_y)
        return BoundingBox(
            x=min_x,
            y=min_y,
            width=width,
            height=height,
            center_x=max(0.0, min(1.0, min_x + (width / 2))),
            center_y=max(0.0, min(1.0, min_y + (height / 2))),
        )

    @staticmethod
    def _empty_result(status: str) -> DistressResult:
        safe_status = status if status in {"no_face", "invalid_frame", "error"} else "error"
        return DistressResult(
            distress_score=0,
            bpm=0,
            event=None,
            bounding_box=BoundingBox(
                x=0,
                y=0,
                width=0,
                height=0,
                center_x=0,
                center_y=0,
            ),
            landmarks=[],
            active_au=[],
            status=safe_status,
        )

    def _update_rppg_estimate(
        self, image: np.ndarray, landmarks: Sequence[Point3D]
    ) -> int:
        green_mean = self._facial_green_channel_mean(image, landmarks)
        if green_mean is None:
            return self._last_bpm

        self._rppg_buffer.append((time.monotonic(), green_mean))
        if len(self._rppg_buffer) < 30:
            return self._last_bpm

        timestamps = np.array([item[0] for item in self._rppg_buffer], dtype=np.float64)
        values = np.array([item[1] for item in self._rppg_buffer], dtype=np.float64)
        duration = max(timestamps[-1] - timestamps[0], 1e-6)
        sampling_rate = (len(values) - 1) / duration
        nyquist = sampling_rate / 2
        high_cut = min(3.0, nyquist * 0.92)
        low_cut = 0.75
        if high_cut <= low_cut or sampling_rate < 2.2:
            return self._last_bpm

        detrended = signal.detrend(values - values.mean())
        try:
            sos = signal.butter(
                2,
                [low_cut / nyquist, high_cut / nyquist],
                btype="bandpass",
                output="sos",
            )
            filtered = signal.sosfiltfilt(sos, detrended)
            frequencies, power = signal.periodogram(filtered, fs=sampling_rate)
        except ValueError:
            return self._last_bpm

        band_mask = (frequencies >= low_cut) & (frequencies <= high_cut)
        if not np.any(band_mask):
            return self._last_bpm

        band_frequencies = frequencies[band_mask]
        band_power = power[band_mask]
        if band_power.size == 0 or float(np.max(band_power)) <= 1e-9:
            return self._last_bpm

        peak_frequency = float(band_frequencies[int(np.argmax(band_power))])
        raw_bpm = int(round(max(45, min(180, peak_frequency * 60))))
        if self._last_bpm == 0:
            self._last_bpm = raw_bpm
        else:
            self._last_bpm = int(round((self._last_bpm * 0.74) + (raw_bpm * 0.26)))
        return self._last_bpm

    def _facial_green_channel_mean(
        self, image: np.ndarray, landmarks: Sequence[Point3D]
    ) -> float | None:
        height, width = image.shape[:2]
        regions = (
            (10, 67, 109, 151, 297, 338),
            (50, 101, 118, 187, 205),
            (280, 330, 347, 411, 425),
        )
        means: list[float] = []
        face_box = self._bounding_box(landmarks)
        expand_x = max(4, int(face_box.width * width * 0.04))
        expand_y = max(4, int(face_box.height * height * 0.035))

        for region in regions:
            xs = [landmarks[index].x * width for index in region]
            ys = [landmarks[index].y * height for index in region]
            left = max(0, int(min(xs)) - expand_x)
            right = min(width, int(max(xs)) + expand_x)
            top = max(0, int(min(ys)) - expand_y)
            bottom = min(height, int(max(ys)) + expand_y)
            if right <= left or bottom <= top:
                continue
            roi = image[top:bottom, left:right]
            if roi.size == 0:
                continue
            means.append(float(np.mean(roi[:, :, 1])))

        if not means:
            return None
        return float(np.mean(means))

    def _detect_smart_event(self, *, au6: float, mouth_open: float) -> str | None:
        now = time.monotonic()
        event: str | None = None

        if (
            au6 >= 0.72
            and self._last_au6 < 0.45
            and now - self._last_spasm_event_at > 1.2
        ):
            event = "Deep Spasm"
            self._last_spasm_event_at = now

        if mouth_open >= 0.72:
            if self._mouth_open_since is None:
                self._mouth_open_since = now
            if (
                now - self._mouth_open_since >= 3.0
                and now - self._last_cry_event_at > 3.0
            ):
                event = "Crying Crisis"
                self._last_cry_event_at = now
        else:
            self._mouth_open_since = None

        self._last_au6 = au6
        return event

    def _synthetic_bpm(self, phase: float) -> int:
        bpm = 132 + math.sin(phase * 1.18) * 10 + math.sin(phase * 0.31) * 6
        return int(round(max(92, min(178, bpm))))

    @staticmethod
    def _synthetic_event(score: int, *, synthetic_tick: int) -> str | None:
        del score
        if synthetic_tick % 37 == 0:
            return "Deep Spasm"
        if synthetic_tick % 73 == 0:
            return "Crying Crisis"
        return None

    def _synthetic_landmarks(self, phase: float) -> list[Point3D]:
        landmarks: list[Point3D] = []
        center_x = 0.5 + math.sin(phase * 0.5) * 0.025
        center_y = 0.5 + math.cos(phase * 0.37) * 0.018
        rx = 0.205 + math.sin(phase * 0.9) * 0.008
        ry = 0.292 + math.cos(phase * 0.7) * 0.009

        for index in range(478):
            angle = (index / 478) * math.tau * 8.0
            band = index / 477
            row = (band * 2.0) - 1.0
            width = rx * math.sqrt(max(0.04, 1.0 - (row * 0.78) ** 2))
            ripple = math.sin(phase + index * 0.19) * 0.006
            x = center_x + (math.sin(angle) * (width + ripple))
            y = center_y + (row * ry) + (math.cos(angle * 0.5) * ripple)
            z = math.cos(angle) * 0.07 + math.sin(row * math.pi) * 0.035
            landmarks.append(
                Point3D(
                    x=max(0.0, min(1.0, x)),
                    y=max(0.0, min(1.0, y)),
                    z=z,
                )
            )

        return landmarks

    def _brow_furrow_intensity(
        self, landmarks: Sequence[Point3D], scale: float
    ) -> float:
        ratio = (
            self._distance(landmarks[9], landmarks[223])
            + self._distance(landmarks[9], landmarks[443])
        ) / (2 * scale)
        return self._inverse_intensity(
            ratio,
            self._calibration.brow_neutral,
            self._calibration.brow_distress_span,
        )

    def _eye_squeeze_intensity(
        self, landmarks: Sequence[Point3D], scale: float
    ) -> float:
        eyelid_pairs = ((159, 145), (158, 153), (386, 374), (385, 380))
        eye_ratio = self._average_distance(landmarks, eyelid_pairs) / scale
        return self._inverse_intensity(
            eye_ratio,
            self._calibration.eye_neutral,
            self._calibration.eye_squeeze_span,
        )

    def _nasolabial_mouth_intensity(
        self, landmarks: Sequence[Point3D], scale: float
    ) -> float:
        nasolabial_ratio = self._distance(landmarks[2], landmarks[13]) / scale
        mouth_open_ratio = self._distance(landmarks[13], landmarks[14]) / scale
        mouth_width_ratio = self._distance(landmarks[61], landmarks[291]) / scale

        nasolabial = self._inverse_intensity(
            nasolabial_ratio,
            self._calibration.nasolabial_neutral,
            self._calibration.nasolabial_span,
        )
        mouth_open = self._forward_intensity(
            mouth_open_ratio,
            self._calibration.mouth_open_neutral,
            self._calibration.mouth_open_span,
        )
        mouth_width = self._forward_intensity(
            mouth_width_ratio,
            self._calibration.mouth_width_neutral,
            self._calibration.mouth_width_span,
        )
        return self._clamp01((0.45 * nasolabial) + (0.35 * mouth_open) + (0.20 * mouth_width))

    def _mouth_open_intensity(
        self, landmarks: Sequence[Point3D], scale: float
    ) -> float:
        mouth_open_ratio = self._distance(landmarks[13], landmarks[14]) / scale
        return self._forward_intensity(
            mouth_open_ratio,
            self._calibration.mouth_open_neutral,
            self._calibration.mouth_open_span,
        )

    def _interpupillary_distance(self, landmarks: Sequence[Point3D]) -> float:
        if len(landmarks) >= 478:
            left_pupil = self._centroid(landmarks, range(468, 473))
            right_pupil = self._centroid(landmarks, range(473, 478))
        else:
            left_pupil = self._centroid(landmarks, (33, 133, 159, 145))
            right_pupil = self._centroid(landmarks, (362, 263, 386, 374))
        return self._distance(left_pupil, right_pupil)

    @staticmethod
    def _centroid(landmarks: Sequence[Point3D], indexes: Iterable[int]) -> Point3D:
        points = [landmarks[index] for index in indexes]
        return Point3D(
            x=sum(point.x for point in points) / len(points),
            y=sum(point.y for point in points) / len(points),
            z=sum(point.z for point in points) / len(points),
        )

    @staticmethod
    def _average_distance(
        landmarks: Sequence[Point3D], index_pairs: Iterable[tuple[int, int]]
    ) -> float:
        distances = [
            InferenceEngine._distance(landmarks[start], landmarks[end])
            for start, end in index_pairs
        ]
        return sum(distances) / len(distances)

    @staticmethod
    def _distance(first: Point3D, second: Point3D) -> float:
        return math.sqrt(
            (first.x - second.x) ** 2
            + (first.y - second.y) ** 2
            + (first.z - second.z) ** 2
        )

    @staticmethod
    def _inverse_intensity(value: float, neutral: float, span: float) -> float:
        return InferenceEngine._clamp01((neutral - value) / span)

    @staticmethod
    def _forward_intensity(value: float, neutral: float, span: float) -> float:
        return InferenceEngine._clamp01((value - neutral) / span)

    @staticmethod
    def _clamp01(value: float) -> float:
        return max(0.0, min(1.0, value))
