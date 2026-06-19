import logging
import os
import threading
from datetime import datetime, timezone
from pathlib import Path
from time import perf_counter

from fastapi import FastAPI, HTTPException, Request, Response
from fastapi.responses import PlainTextResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest
from pydantic import BaseModel


CONFIG_DIR = Path("/app/config")
LOG_DIR = Path("/app/logs")
LOG_FILE = LOG_DIR / "app.log"
DEFAULT_WELCOME = "Welcome to the custom app"
DEFAULT_LOG_LEVEL = "INFO"

app = FastAPI(title="Custom Log App")

LOG_REQUESTS_TOTAL = Counter("app_log_requests_total", "Total POST /log requests")
LOG_REQUESTS_SUCCESS_TOTAL = Counter("app_log_requests_success_total", "Successful POST /log requests")
LOG_REQUESTS_FAILURE_TOTAL = Counter("app_log_requests_failure_total", "Failed POST /log requests")
LOG_REQUEST_PROCESSING_SECONDS = Histogram(
    "app_log_request_processing_seconds",
    "POST /log request processing time in seconds",
)
LOG_REQUEST_AVERAGE_SECONDS = Gauge(
    "app_log_request_average_seconds",
    "Average POST /log request processing time in seconds",
)
_metrics_lock = threading.Lock()
_log_request_count = 0
_log_request_duration_total = 0.0


class LogRequest(BaseModel):
    message: str


def observe_log_request(duration: float, success: bool) -> None:
    global _log_request_count, _log_request_duration_total

    LOG_REQUESTS_TOTAL.inc()
    if success:
        LOG_REQUESTS_SUCCESS_TOTAL.inc()
    else:
        LOG_REQUESTS_FAILURE_TOTAL.inc()
    LOG_REQUEST_PROCESSING_SECONDS.observe(duration)

    with _metrics_lock:
        _log_request_count += 1
        _log_request_duration_total += duration
        LOG_REQUEST_AVERAGE_SECONDS.set(_log_request_duration_total / _log_request_count)


def read_config_value(name: str, default: str) -> str:
    path = CONFIG_DIR / name
    try:
        value = path.read_text(encoding="utf-8").strip()
    except FileNotFoundError:
        value = os.getenv(name, default)
    return value or default


def configure_logging() -> logging.Logger:
    level_name = read_config_value("LOG_LEVEL", DEFAULT_LOG_LEVEL).upper()
    level = getattr(logging, level_name, logging.INFO)
    logger = logging.getLogger("custom-log-app")
    logger.setLevel(level)

    if not logger.handlers:
        handler = logging.StreamHandler()
        handler.setFormatter(logging.Formatter("%(message)s"))
        logger.addHandler(handler)

    return logger


@app.middleware("http")
async def collect_log_metrics(request: Request, call_next):
    if request.method != "POST" or request.url.path != "/log":
        return await call_next(request)

    started_at = perf_counter()
    try:
        response = await call_next(request)
    except Exception:
        observe_log_request(perf_counter() - started_at, success=False)
        raise

    observe_log_request(perf_counter() - started_at, success=response.status_code < 400)
    return response


@app.get("/", response_class=PlainTextResponse)
def root() -> str:
    return read_config_value("WELCOME_MESSAGE", DEFAULT_WELCOME)


@app.get("/status")
def status() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/metrics")
def metrics() -> Response:
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.post("/log")
def write_log(payload: LogRequest) -> dict[str, str]:
    message = payload.message.strip()
    if not message:
        raise HTTPException(status_code=400, detail="message must not be empty")

    LOG_DIR.mkdir(parents=True, exist_ok=True)
    pod_name = os.getenv("HOSTNAME", "unknown-pod")
    timestamp = datetime.now(timezone.utc).isoformat()
    entry = f"{timestamp} pod={pod_name} message={message}"

    with LOG_FILE.open("a", encoding="utf-8") as log_file:
        log_file.write(entry + "\n")

    configure_logging().info(entry)
    return {"status": "logged", "pod": pod_name, "message": message}


@app.get("/logs", response_class=PlainTextResponse)
def read_logs() -> str:
    if not LOG_FILE.exists():
        return ""
    return LOG_FILE.read_text(encoding="utf-8")
