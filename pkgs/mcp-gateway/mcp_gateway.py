"""Minimal MCP gateway.

Exposes a small meta-tool surface over streamable HTTP and proxies calls to
stdio and streamable HTTP MCP backends. Backend results are forwarded as their
original content blocks, without duplicating them into structuredContent.
"""

from __future__ import annotations

import argparse
import asyncio
import contextlib
import hmac
import json
import logging
import os
import re
import shlex
import time
from contextlib import AsyncExitStack
from dataclasses import dataclass
from typing import Any

import uvicorn
import yaml
from mcp import ClientSession, types
from mcp.client.stdio import StdioServerParameters, stdio_client
from mcp.client.streamable_http import create_mcp_http_client, streamable_http_client
from mcp.server.mcpserver import MCPServer
from mcp.server.transport_security import TransportSecuritySettings
from starlette.datastructures import Headers
from starlette.responses import JSONResponse

log = logging.getLogger("mcp-gateway")

DEFAULT_CONFIG = "/config.yaml"
SEARCH_LIMIT = 8
MAX_DESCRIPTION = 160
BACKEND_RETRY_COOLDOWN = 60.0


def _one_line(value: Any, limit: int = 300) -> str:
    text = " ".join(str(value).split())
    if len(text) > limit:
        return text[: limit - 3] + "..."
    return text


def _error(message: str) -> types.CallToolResult:
    return types.CallToolResult(
        content=[types.TextContent(type="text", text=_one_line(message, 500))],
        is_error=True,
    )


def _split_command(command: Any) -> list[str]:
    if isinstance(command, list):
        return [str(part) for part in command]
    return shlex.split(str(command))


@dataclass
class Job:
    kind: str
    payload: Any
    future: asyncio.Future[Any]


class Backend:
    """One upstream MCP server, connected lazily in a dedicated worker task."""

    def __init__(self, name: str, spec: dict[str, Any]) -> None:
        self.name = name
        self.description = _one_line(spec.get("description", ""), 500)
        self.http_url = spec.get("http_url")
        self.headers = {
            str(k): str(v)
            for k, v in (spec.get("headers") or {}).items()
            if v is not None
        }
        self.command = _split_command(spec["command"]) if spec.get("command") else []
        self.cwd = spec.get("cwd")
        self.env = {
            str(k): str(v)
            for k, v in (spec.get("env") or {}).items()
            if v is not None
        }
        self._queue: asyncio.Queue[Job | None] | None = None
        self._task: asyncio.Task[None] | None = None
        self._tools: list[types.Tool] | None = None
        self._tools_lock = asyncio.Lock()
        self._last_error: str | None = None
        self._last_error_at: float | None = None

    @property
    def last_error(self) -> str | None:
        return self._last_error

    @property
    def cached_tools(self) -> list[types.Tool] | None:
        return self._tools

    def in_cooldown(
        self, cooldown: float = BACKEND_RETRY_COOLDOWN
    ) -> bool:
        return (
            self._last_error is not None
            and self._last_error_at is not None
            and time.monotonic() - self._last_error_at < cooldown
        )

    def mark_error(self, message: str) -> None:
        self._last_error = _one_line(message, 200)
        self._last_error_at = time.monotonic()

    def clear_error(self) -> None:
        self._last_error = None
        self._last_error_at = None

    async def _connect(self) -> tuple[AsyncExitStack, ClientSession]:
        stack = AsyncExitStack()
        try:
            if self.http_url:
                log.info("%s: connecting to %s", self.name, self.http_url)
                client = create_mcp_http_client(headers=self.headers or None)
                await stack.enter_async_context(client)
                streams = await stack.enter_async_context(
                    streamable_http_client(str(self.http_url), http_client=client)
                )
            else:
                if not self.command:
                    raise RuntimeError("backend has neither http_url nor command")
                log.info("%s: starting %s", self.name, " ".join(self.command))
                params = StdioServerParameters(
                    command=self.command[0],
                    args=self.command[1:],
                    env=self.env or None,
                    cwd=self.cwd,
                )
                streams = await stack.enter_async_context(stdio_client(params))

            session = await stack.enter_async_context(
                ClientSession(streams[0], streams[1])
            )
            await session.initialize()
            log.info("%s: connected", self.name)
            return stack, session
        except BaseException:
            with contextlib.suppress(Exception):
                await stack.aclose()
            raise

    async def _teardown(
        self, stack: AsyncExitStack | None, session: ClientSession | None
    ) -> None:
        if stack is not None:
            with contextlib.suppress(Exception):
                await stack.aclose()

    async def _worker(self) -> None:
        assert self._queue is not None
        stack: AsyncExitStack | None = None
        session: ClientSession | None = None
        try:
            while True:
                job = await self._queue.get()
                if job is None:
                    break

                try:
                    if session is None:
                        stack, session = await self._connect()

                    if job.kind == "list_tools":
                        result = await session.list_tools()
                        self._tools = list(result.tools)
                        self.clear_error()
                        log.info(
                            "%s: ready (%d tools)",
                            self.name,
                            len(self._tools),
                        )
                        job.future.set_result(self._tools)
                    elif job.kind == "call_tool":
                        tool_name, arguments = job.payload
                        result = await session.call_tool(tool_name, arguments)
                        self.clear_error()
                        job.future.set_result(result)
                    else:
                        raise RuntimeError(f"unknown job: {job.kind}")
                except asyncio.CancelledError:
                    if not job.future.done():
                        job.future.cancel()
                    raise
                except Exception as exc:
                    self.mark_error(f"{type(exc).__name__}: {exc}")
                    log.warning(
                        "%s: unavailable: %s (will reconnect on next use)",
                        self.name,
                        self._last_error,
                    )
                    await self._teardown(stack, session)
                    stack = None
                    session = None
                    if not job.future.done():
                        job.future.set_exception(exc)
        finally:
            await self._teardown(stack, session)

    def _ensure_worker(self) -> None:
        if self._task is None or self._task.done():
            self._queue = asyncio.Queue()
            self._task = asyncio.create_task(
                self._worker(), name=f"mcp-backend-{self.name}"
            )

    async def _request(self, kind: str, payload: Any = None) -> Any:
        self._ensure_worker()
        assert self._queue is not None
        loop = asyncio.get_running_loop()
        future: asyncio.Future[Any] = loop.create_future()
        await self._queue.put(Job(kind, payload, future))
        return await future

    async def get_tools(self) -> list[types.Tool]:
        if self._tools is not None:
            return self._tools
        async with self._tools_lock:
            if self._tools is None:
                tools = await self._request("list_tools")
                self._tools = list(tools)
            return self._tools

    async def call_tool(self, tool_name: str, arguments: dict[str, Any]) -> Any:
        return await self._request("call_tool", (tool_name, arguments))

    async def close(self) -> None:
        if self._task is None or self._queue is None:
            return
        await self._queue.put(None)
        try:
            await asyncio.wait_for(self._task, timeout=5)
        except (asyncio.TimeoutError, asyncio.CancelledError):
            self._task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self._task


class Gateway:
    def __init__(self, backends_cfg: dict[str, dict[str, Any]]) -> None:
        self.backends = {
            str(name): Backend(str(name), spec or {})
            for name, spec in backends_cfg.items()
        }

    async def all_tools(
        self,
    ) -> tuple[list[tuple[Backend, types.Tool]], list[tuple[str, str]]]:
        names = list(self.backends)
        tools: list[tuple[Backend, types.Tool]] = []
        unavailable: list[tuple[str, str]] = []
        active: list[str] = []

        for name in names:
            backend = self.backends[name]
            if backend.in_cooldown():
                if backend.cached_tools is not None:
                    for tool in backend.cached_tools:
                        tools.append((backend, tool))
                unavailable.append(
                    (name, backend.last_error or "unavailable")
                )
            else:
                active.append(name)

        fetched = (
            await asyncio.gather(
                *(self.backends[name].get_tools() for name in active),
                return_exceptions=True,
            )
            if active
            else []
        )

        for name, result in zip(active, fetched):
            backend = self.backends[name]
            if isinstance(result, BaseException):
                message = backend.last_error or _one_line(
                    f"{type(result).__name__}: {result}", 200
                )
                backend.mark_error(message)
                unavailable.append((name, message))
                continue
            for tool in result:
                tools.append((backend, tool))
            if backend.last_error is not None:
                unavailable.append((name, backend.last_error))
        return tools, unavailable

    async def search(self, query: str) -> str:
        query = query.strip()
        if not query:
            return _error("query must not be empty")
        query_l = query.lower()
        query_tokens = re.findall(r"[a-z0-9]+", query_l)
        tools, unavailable = await self.all_tools()

        scored: list[tuple[int, str, str, str, types.Tool]] = []
        for backend, tool in tools:
            name_l = tool.name.lower()
            server_l = backend.name.lower()
            description = _one_line(tool.description or "", MAX_DESCRIPTION)
            description_l = description.lower()

            score = 0
            if query_l == name_l:
                score += 40
            elif query_l in name_l:
                score += 20
            if query_l == server_l:
                score += 25
            elif query_l in server_l:
                score += 12
            if query_l in description_l:
                score += 6

            for token in query_tokens:
                if token == name_l:
                    score += 20
                elif token in name_l:
                    score += 8
                if token in server_l:
                    score += 5
                if token in description_l:
                    score += 2

            if score > 0:
                scored.append(
                    (score, backend.name, tool.name, description, tool)
                )

        scored.sort(key=lambda item: (-item[0], item[1], item[2]))
        lines: list[str] = []
        for _, server, name, description, tool in scored[:SEARCH_LIMIT]:
            schema = tool.input_schema or {}
            properties = schema.get("properties") if isinstance(schema, dict) else None
            args = ""
            if isinstance(properties, dict) and properties:
                args = f" ({', '.join(str(key) for key in properties)})"
            suffix = f": {description}" if description else ""
            lines.append(f"{server}/{name}{args}{suffix}")

        if unavailable:
            lines.append(
                "unavailable: "
                + "; ".join(f"{name} ({message})" for name, message in unavailable)
            )

        if not lines:
            return f"no tools matched {query!r}"
        return "\n".join(lines)

    async def describe(self, server: str, tool: str) -> str:
        backend = self.backends.get(server)
        if backend is None:
            return _error(f"unknown server: {server}")
        try:
            tools = await backend.get_tools()
        except Exception as exc:
            return _error(f"{server}: {type(exc).__name__}: {exc}")
        for item in tools:
            if item.name == tool:
                payload = {
                    "description": item.description or "",
                    "inputSchema": item.input_schema,
                }
                return json.dumps(
                    payload, ensure_ascii=False, separators=(",", ":")
                )
        return _error(f"unknown tool: {server}/{tool}")

    async def invoke(
        self, server: str, tool: str, arguments: dict[str, Any] | None
    ) -> types.CallToolResult:
        backend = self.backends.get(server)
        if backend is None:
            return _error(f"unknown server: {server}")
        try:
            result = await backend.call_tool(tool, arguments or {})
        except Exception as exc:
            return _error(f"{server}/{tool}: {type(exc).__name__}: {exc}")

        if not isinstance(result, types.CallToolResult):
            return _error(f"{server}/{tool}: unexpected result type")

        content = list(result.content)
        if not content and result.structured_content is not None:
            content = [
                types.TextContent(
                    type="text",
                    text=json.dumps(
                        result.structured_content,
                        ensure_ascii=False,
                        separators=(",", ":"),
                    ),
                )
            ]
        return types.CallToolResult(
            content=content,
            is_error=bool(result.is_error),
        )

    async def close(self) -> None:
        for backend in self.backends.values():
            await backend.close()


class BearerAuthMiddleware:
    def __init__(self, app: Any, token: str, public_paths: set[str]) -> None:
        self.app = app
        self.token = token
        self.public_paths = public_paths

    async def __call__(self, scope: dict[str, Any], receive: Any, send: Any) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        path = scope.get("path", "")
        if path == "/health" and path in self.public_paths:
            response = JSONResponse({"status": "ok"})
            await response(scope, receive, send)
            return

        headers = Headers(scope=scope)
        authorization = headers.get("authorization", "")
        parts = authorization.split(None, 1)
        if (
            len(parts) != 2
            or parts[0].lower() != "bearer"
            or not hmac.compare_digest(parts[1].strip(), self.token)
        ):
            response = JSONResponse(
                {"error": "unauthorized"},
                status_code=401,
                headers={"WWW-Authenticate": "Bearer"},
            )
            await response(scope, receive, send)
            return

        await self.app(scope, receive, send)


def _load_config(path: str) -> dict[str, Any]:
    with open(path, encoding="utf-8") as handle:
        config = yaml.safe_load(handle) or {}
    if not isinstance(config, dict):
        raise RuntimeError(f"{path}: config must be a YAML mapping")
    return config


async def _serve(config: dict[str, Any], token: str, public_paths: set[str]) -> None:
    server_cfg = config.get("server") or {}
    host = os.environ.get("MCP_GATEWAY_HOST") or server_cfg.get("host") or "0.0.0.0"
    port = int(
        os.environ.get("MCP_GATEWAY_PORT") or server_cfg.get("port") or 39400
    )
    log_level = (os.environ.get("MCP_GATEWAY_LOG_LEVEL") or "info").upper()
    if log_level not in ("DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"):
        log_level = "INFO"

    gateway = Gateway(config.get("backends") or {})
    backend_names = ", ".join(gateway.backends) or "none"
    log.info(
        "configured %d backends (lazy connect): %s",
        len(gateway.backends),
        backend_names,
    )

    mcp = MCPServer(
        "mcp-gateway",
        log_level=log_level,
    )

    @mcp.tool(
        name="list_backends",
        description="List backend names and descriptions.",
        structured_output=False,
    )
    async def list_backends() -> str:
        if not gateway.backends:
            return "no backends configured"
        return "\n".join(
            f"{name}: {backend.description}"
            for name, backend in gateway.backends.items()
        )

    @mcp.tool(
        name="search_tools",
        description="Search tools across all backends by keywords.",
        structured_output=False,
    )
    async def search_tools(query: str) -> Any:
        return await gateway.search(query)

    @mcp.tool(
        name="describe",
        description="Get the full input schema for one backend tool.",
        structured_output=False,
    )
    async def describe(server: str, tool: str) -> Any:
        return await gateway.describe(server, tool)

    @mcp.tool(
        name="invoke",
        description="Invoke a backend tool with an arguments object; returns its result unchanged.",
        structured_output=False,
    )
    async def invoke(
        server: str, tool: str, arguments: dict[str, Any] | None = None
    ) -> Any:
        return await gateway.invoke(server, tool, arguments)

    app = mcp.streamable_http_app(
        streamable_http_path="/mcp",
        transport_security=TransportSecuritySettings(
            enable_dns_rebinding_protection=False
        ),
        host=str(host),
    )
    app.add_middleware(
        BearerAuthMiddleware,
        token=token,
        public_paths=public_paths,
    )

    uvicorn_config = uvicorn.Config(
        app,
        host=str(host),
        port=port,
        log_level=log_level.lower(),
        access_log=False,
    )
    server = uvicorn.Server(uvicorn_config)
    log.info("listening on http://%s:%s/mcp", host, port)
    try:
        await server.serve()
    finally:
        await gateway.close()


def main() -> None:
    parser = argparse.ArgumentParser(description="Minimal MCP gateway")
    parser.add_argument(
        "--config",
        default=os.environ.get("MCP_GATEWAY_CONFIG", DEFAULT_CONFIG),
        help="Path to the YAML config file",
    )
    args = parser.parse_args()

    config = _load_config(args.config)
    auth_cfg = config.get("auth") or {}
    auth_enabled = bool(auth_cfg.get("enabled", True))
    token = os.environ.get("MCP_GATEWAY_TOKEN") or str(
        auth_cfg.get("bearer_token") or ""
    )
    if auth_enabled and not token:
        raise SystemExit(
            "bearer token is required: set MCP_GATEWAY_TOKEN or auth.bearer_token"
        )
    public_paths = {
        str(path) for path in (auth_cfg.get("public_paths") or ["/health"])
    }
    if not auth_enabled:
        token = ""

    logging.basicConfig(
        level=(os.environ.get("MCP_GATEWAY_LOG_LEVEL") or "INFO").upper(),
        format="%(levelname)s %(name)s: %(message)s",
    )
    asyncio.run(_serve(config, token, public_paths))


if __name__ == "__main__":
    main()
