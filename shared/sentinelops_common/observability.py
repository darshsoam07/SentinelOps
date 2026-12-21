from time import perf_counter

from fastapi import HTTPException, Response
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    CollectorRegistry,
    Counter,
    Histogram,
    generate_latest,
)
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncEngine


def instrument(app, engine):
    registry = CollectorRegistry()
    requests = Counter(
        "http_requests",
        "Completed HTTP requests",
        ["method", "route", "status"],
        registry=registry,
    )

    duration = Histogram(
        "http_request_duration_seconds",
        "Time to response headers",
        ["method", "route"],
        registry=registry,
    )

    @app.middleware("http")
    async def measure(request, call_next):
        start = perf_counter()
        status = 500
        try:
            response = await call_next(request)
            status = response.status_code
            return response
        finally:
            route = getattr(request.scope.get("route"), "path", "unmatched")
            requests.labels(request.method, route, str(status)).inc()
            duration.labels(request.method, route).observe(perf_counter() - start)

    @app.get("/ready")
    async def ready():
        if engine is not None:
            try:
                if isinstance(engine, AsyncEngine):
                    async with engine.connect() as connection:
                        await connection.execute(text("SELECT 1"))
                else:
                    with engine.connect() as connection:
                        connection.execute(text("SELECT 1"))
            except (SQLAlchemyError, OSError, TimeoutError) as exc:
                raise HTTPException(503, "Database unavailable") from exc
        return {
            "status": "ready",
            "storage": "postgresql" if engine is not None else "memory",
        }

    @app.get("/metrics")
    async def metrics():
        return Response(generate_latest(registry), media_type=CONTENT_TYPE_LATEST)
