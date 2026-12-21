# Pin digest for production: FROM python:3.12-slim-bookworm@sha256:<DIGEST>
FROM python:3.12-slim-bookworm AS builder
ARG SERVICE_PATH
WORKDIR /build
RUN pip install --no-cache-dir --upgrade pip setuptools wheel
COPY shared /tmp/shared
COPY constraints-runtime.txt ./
COPY ${SERVICE_PATH}/requirements.txt ./requirements.in
RUN sed 's|^-c .*constraints-runtime\.txt|-c constraints-runtime.txt|' requirements.in > requirements.txt
RUN pip install --no-cache-dir --prefix=/install /tmp/shared -r requirements.txt

# Pin digest for production: FROM python:3.12-slim-bookworm@sha256:<DIGEST>
FROM python:3.12-slim-bookworm
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
ARG SERVICE_PATH
WORKDIR /srv
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir --upgrade pip \
    && rm -rf /usr/local/lib/python3.12/ensurepip
COPY --from=builder /install /usr/local
COPY ${SERVICE_PATH}/app app
COPY ${SERVICE_PATH}/alembic alembic
COPY ${SERVICE_PATH}/alembic.ini .
USER 10001
HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2)"]
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
