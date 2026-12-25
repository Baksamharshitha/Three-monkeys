#!/bin/sh
set -e
mkdir -p /home/data/uploads/banners /home/data/uploads/addons
exec python -m uvicorn backend.main:app --host 0.0.0.0 --port "${PORT:-8000}" --workers 1
