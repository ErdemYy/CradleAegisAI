# CradleAegis AI

> Real-time neonatal distress intelligence for NICU environments.

[![Flutter](https://img.shields.io/badge/Flutter-Mobile%20HUD-00BFA5?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev/)
[![FastAPI](https://img.shields.io/badge/FastAPI-WebSocket%20AI-00BFA5?style=for-the-badge&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Next.js](https://img.shields.io/badge/Next.js-3D%20Website-000000?style=for-the-badge&logo=nextdotjs&logoColor=white)](https://nextjs.org/)
[![Clinical Dark](https://img.shields.io/badge/UI-Clinical%20Luxe-FFAB00?style=for-the-badge)](#clinical-luxe-interface)

CradleAegis AI is a full-stack medical-tech prototype that converts contactless
camera signals into a live neonatal distress telemetry layer. The system combines
Flutter, Python/FastAPI, MediaPipe Face Mesh, OpenCV, rPPG signal processing,
WebSocket streaming, haptic alerts, voice commands, telemetry charts, and a 3D
Next.js presentation website.

The product vision is simple: detect silent neonatal distress in real time,
without attaching extra sensors to the baby.

> Disclaimer: CradleAegis AI is a research and demonstration prototype. It is
> not a certified medical device and must not be used for diagnosis, treatment,
> or clinical decision-making without regulatory validation and clinical trials.

## Highlights

- Real-time frame analysis over WebSocket, with no REST polling loop.
- MediaPipe-based facial landmark analysis for neonatal micro-mimic signals.
- Dynamic CDI, Clinical Distress Index, from active facial action units.
- rPPG pulse estimation from forehead and cheek green-channel time series.
- Live Flutter camera visor with holographic face mesh overlay.
- Crisis mode with pulsing arterial red UI and heartbeat haptics.
- Voice HUD for hands-free commands such as mock stream and report export.
- Multi-pod ward dashboard for monitoring multiple incubator pods.
- RAM-only session telemetry with PDF/JSON-style clinical export pipeline.
- Next.js 3D website with React Three Fiber hero scene and interactive charts.

## Repository Layout

```text
CradleAegis AI/
|-- backend/     # FastAPI, WebSocket bridge, OpenCV, MediaPipe inference
|-- frontend/    # Flutter mobile and web clinical monitor
|-- website/     # Next.js App Router promotional web experience
`-- README.md
```

## System Architecture

```mermaid
flowchart LR
    Camera["Flutter Camera Stream"] --> Encode["YUV420 to JPEG/Base64"]
    Encode --> Throttle["FPS Throttle / Isolate"]
    Throttle --> WS["/ws/analyze WebSocket"]
    WS --> CV["OpenCV Decode"]
    CV --> AI["MediaPipe + Inference Engine"]
    AI --> Signals["CDI + BPM + AU + Events"]
    Signals --> HUD["Flutter Clinical HUD"]
    Signals --> History["RAM Telemetry Buffer"]
    History --> Report["Clinical Session Export"]
```

## Backend

The backend is a FastAPI service optimized for low-latency frame processing.

Core responsibilities:

- Accept JPEG frames over `/ws/analyze`.
- Decode incoming frames using OpenCV.
- Run facial landmark inference through MediaPipe Face Mesh.
- Return normalized landmarks, bounding boxes, active action units, CDI score,
  rPPG BPM, and smart event annotations.
- Accept real-time config updates from Flutter without restarting the stream.

Example output:

```json
{
  "distress_score": 85,
  "bpm": 142,
  "event": "Deep Spasm",
  "bounding_box": { "x": 0.31, "y": 0.18, "width": 0.38, "height": 0.46 },
  "landmarks": [{ "x": 0.48, "y": 0.36, "z": -0.02 }],
  "active_au": ["AU4", "AU6"]
}
```

Run locally:

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
```

## Flutter App

The Flutter app is the clinical command surface. It connects camera, AI,
telemetry, haptics, voice commands, and multi-pod monitoring into a single
Clinical-Luxe interface.

Key screens:

- Live: camera visor, dynamic face mesh, CDI, BPM, AU status, crisis alerts.
- Telemetry: distress curve, mean/peak CDI, smart event markers, export action.
- Ward: four-pod command view with autonomous focus on critical pods.
- Config: micro-mimic gain, alarm threshold, frame sampling, security posture.

Run locally:

```bash
cd frontend
flutter pub get
flutter run
```

Useful checks:

```bash
flutter analyze
flutter test
flutter build web --debug
```

## Website

The `website/` app is the official product presentation portal. It uses Next.js
App Router, Tailwind CSS, Framer Motion, React Three Fiber, drei, and Recharts.

Experience layers:

- 3D neonatal face mesh hero rendered in WebGL.
- Glassmorphism bento grid for core technologies.
- Interactive telemetry demo with smart annotation markers.
- Clinical demo request form with secure uplink shimmer feedback.

Run locally:

```bash
cd website
npm install
npm run dev
```

Production build:

```bash
npm run lint
npx tsc --noEmit
npm run build
npm start
```

## Clinical-Luxe Interface

The interface follows a dark medical design system:

| Token | Use |
| --- | --- |
| `#000000` / `#0A0A0C` | Void clinical background |
| `#00BFA5` | Bio-Mint safe state and primary signal |
| `#FFAB00` | Clinical Amber warnings and event markers |
| `#FF1744` | Arterial Red critical distress state |
| `#8A9BB2` | Slate Blue secondary text and chart axes |

Telemetry values use tabular numeric typography to prevent layout jitter while
CDI, BPM, FPS, and session metrics update in real time.

## Smart Events

CradleAegis AI can emit smart annotations alongside the distress score:

- `Deep Spasm`: sudden AU6 spike.
- `Crying Crisis`: sustained open-mouth pattern.
- `Baseline`: no active clinical facial event.

These annotations are shown in both the live UI and telemetry history chart.

## Security Posture

- No frame polling or REST upload loop in the live pipeline.
- WebSocket connection is disposed when the screen is closed.
- Camera resources are disposed on navigation or fail-closed stream state.
- Session telemetry is held in memory for live clinical review.
- Raw image persistence is intentionally avoided by default.

## Suggested Demo Flow

1. Start the backend on `127.0.0.1:8000`.
2. Launch the Flutter app.
3. Open the Live screen and switch between real camera and mock stream.
4. Adjust frame sampling and alarm threshold in Config.
5. Trigger a critical CDI state and observe haptic/crisis UI behavior.
6. Open Telemetry and export the session report.
7. Visit the Next.js website for the product-level 3D presentation.

## Tech Stack

| Layer | Stack |
| --- | --- |
| Backend | Python, FastAPI, WebSocket, OpenCV, MediaPipe, NumPy, SciPy |
| Mobile | Flutter, Riverpod, camera, fl_chart, speech_to_text, haptics |
| Web | Next.js, React, Tailwind CSS, Framer Motion, R3F, drei, Recharts |
| Reports | path_provider, pdf/session export services |

## Roadmap

- Add clinical calibration profiles by age, gestational week, and NICU unit.
- Add validated rPPG confidence scoring and signal quality index.
- Add encrypted on-device session bundles.
- Add clinician review timeline with annotation editing.
- Prepare formal clinical validation protocol and regulatory documentation.

## License

Copyright (c) ErdemYy.

This repository currently does not declare an open-source license. All rights
are reserved unless a license file is added.
