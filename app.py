"""Root launcher for Three Monkeys Cloud Kitchen FastAPI server & Admin Console."""
import os
from pathlib import Path

from dotenv import load_dotenv
import uvicorn

load_dotenv(Path(__file__).resolve().parent / ".env")

if __name__ == "__main__":
    host = os.getenv("APP_HOST", "0.0.0.0")
    port = int(os.getenv("PORT") or os.getenv("APP_PORT", "8000"))
    is_azure = bool(os.getenv("WEBSITE_SITE_NAME") or os.getenv("AZURE_PRODUCTION"))
    reload_env = os.getenv("APP_RELOAD", "false" if is_azure else "true").strip().lower()
    reload_flag = (not is_azure) and reload_env in ("1", "true", "yes")
    uvicorn.run("backend.main:app", host=host, port=port, reload=reload_flag)
