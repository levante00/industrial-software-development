import logging
import os
from datetime import datetime, timezone
from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.responses import PlainTextResponse
from pydantic import BaseModel


CONFIG_DIR = Path("/app/config")
LOG_DIR = Path("/app/logs")
LOG_FILE = LOG_DIR / "app.log"
DEFAULT_WELCOME = "Welcome to the custom app"
DEFAULT_LOG_LEVEL = "INFO"

app = FastAPI(title="Custom Log App")


class LogRequest(BaseModel):
    message: str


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


@app.get("/", response_class=PlainTextResponse)
def root() -> str:
    return read_config_value("WELCOME_MESSAGE", DEFAULT_WELCOME)


@app.get("/status")
def status() -> dict[str, str]:
    return {"status": "ok"}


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
