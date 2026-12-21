"""Build the fixture ASGI app with a connection pool scoped to its temporary schema."""

import os
from functools import partial
from unittest.mock import patch

from sqlalchemy import create_engine
from sqlalchemy.ext.asyncio import create_async_engine


def build():
    schema = os.environ["PG_TEST_SCHEMA"]
    async_factory = partial(
        create_async_engine,
        connect_args={"server_settings": {"search_path": schema}},
    )
    sync_factory = partial(
        create_engine,
        connect_args={"options": f"-csearch_path={schema}"},
    )
    with (
        patch("sqlalchemy.create_engine", sync_factory),
        patch("sqlalchemy.ext.asyncio.create_async_engine", async_factory),
    ):
        from app.main import app
    return app
