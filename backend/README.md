# CradleAegis AI Backend

FastAPI infrastructure for contactless neonatal micro-mimic analysis.

## Run

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

## Privacy Model

- Incoming frames are processed in RAM only.
- No upload, capture, frame, or recording directory is used by the service.
- WebSocket failures return sanitized status payloads and never expose stack traces to clients.
- This is an engineering scaffold, not a certified medical device or completed HIPAA/KVKK compliance program.
