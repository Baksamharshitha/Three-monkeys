FROM python:3.12-slim

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    AZURE_PRODUCTION=1 \
    THREE_MONKEYS_DB=/data/three_monkeys.db \
    UPLOADS_DIR=/data/uploads

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .
COPY backend ./backend
COPY mobile_app/assets/images ./mobile_app/assets/images

RUN mkdir -p /data/uploads/banners /data/uploads/addons
VOLUME ["/data"]

EXPOSE 8000
CMD ["sh", "-c", "python -m uvicorn backend.main:app --host 0.0.0.0 --port ${PORT:-8000} --workers 1"]
