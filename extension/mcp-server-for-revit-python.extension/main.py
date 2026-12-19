# -*- coding: utf-8 -*-
import logging
import os
import re
import sys
import httpx
import anyio
from mcp.server.fastmcp import FastMCP, Image, Context
from tools import sessions
import base64
from typing import Optional, Dict, Any, Union

# Create a generic MCP server for interacting with Revit
# Use stateless_http=True and json_response=True for better compatibility
mcp = FastMCP(
    "Revit MCP Server", 
    host="127.0.0.1", 
    port=8000,
    stateless_http=True,
    json_response=True
)


# Secret key written by the extension inside Revit (revit_mcp/security.py).
KEY_FILE = os.path.join(os.environ.get("APPDATA", ""), "pyRevit", "mcp_routes.key")
# httpx logs full URLs at INFO level, which would put the key in log files.
logging.getLogger("httpx").setLevel(logging.WARNING)
_KEY_PARAM_RE = re.compile(r"([?&]key=)[^&\s'\"#]+", re.IGNORECASE)


def _sanitize_error(exc: Exception) -> str:
    msg = str(exc) or type(exc).__name__
    return _KEY_PARAM_RE.sub(r"\1***", msg)


def _with_key(params: Optional[Dict] = None) -> Dict:
    """Add the key to the query string. Without a key file, Revit refuses the call."""
    try:
        with open(KEY_FILE, encoding="ascii") as handle:
            key = handle.read().strip()
    except OSError:
        key = ""
    return {**(params or {}), "key": key}



async def revit_get(endpoint: str, ctx: Context = None, **kwargs) -> Union[Dict, str]:
    """Simple GET request to Revit API"""
    return await _revit_call("GET", endpoint, ctx=ctx, **kwargs)


async def revit_post(endpoint: str, data: Dict[str, Any], ctx: Context = None, **kwargs) -> Union[Dict, str]:
    """Simple POST request to Revit API"""
    return await _revit_call("POST", endpoint, data=data, ctx=ctx, **kwargs)


async def revit_image(endpoint: str, ctx: Context = None) -> Union[Image, str]:
    """GET request that returns an Image object"""
    try:
        transport = httpx.AsyncHTTPTransport(http1=True, http2=False)
        async with httpx.AsyncClient(timeout=60.0, transport=transport, trust_env=False) as client:
            base_url, problem = await sessions.resolve(_with_key)
            if problem:
                return problem
            response = await client.get(f"{base_url}{endpoint}", params=_with_key())

            if response.status_code == 200:
                data = response.json()
                image_bytes = base64.b64decode(data["image_data"])
                return Image(data=image_bytes, format="png")
            else:
                return f"Error: {response.status_code} - {response.text}"
    except httpx.TimeoutException:
        return "Error: Image export timed out after 60 seconds."
    except Exception as e:
        msg = _sanitize_error(e)
        return f"Error: {msg}"


async def _revit_call(method: str, endpoint: str, data: Dict = None, ctx: Context = None,
                     timeout: float = 30.0, params: Dict = None) -> Union[Dict, str]:
    """Internal function handling all HTTP calls"""
    try:
        transport = httpx.AsyncHTTPTransport(http1=True, http2=False)
        async with httpx.AsyncClient(timeout=timeout, transport=transport, trust_env=False) as client:
            # Which Revit to use is decided for every call (see tools/sessions.py).
            base_url, problem = await sessions.resolve(_with_key)
            if problem:
                return problem
            url = f"{base_url}{endpoint}"

            if method == "GET":
                response = await client.get(url, params=_with_key(params))
            else:  # POST
                response = await client.post(url, json=data, params=_with_key(), headers={"Content-Type": "application/json"})

            return response.json() if response.status_code == 200 else f"Error: {response.status_code} - {response.text}"
    except httpx.TimeoutException:
        return f"Error: Request timed out after {timeout} seconds. The operation may still be running in Revit."
    except Exception as e:
        msg = _sanitize_error(e)
        return f"Error: {msg}"


# Register all tools BEFORE the main block
from tools import register_tools
from tools.session_tools import register_session_tools
register_tools(mcp, revit_get, revit_post, revit_image)
register_session_tools(mcp, _with_key)


async def run_combined_async():
    """Run server with both SSE and streamable-http endpoints.

    This allows clients to connect via either:
    - SSE: GET /sse, POST /messages/
    - Streamable-HTTP: POST/GET /mcp
    """
    import uvicorn

    # Get the streamable-http app first - it has the proper lifespan
    # that initializes the session manager's task group
    http_app = mcp.streamable_http_app()

    # Get SSE routes (SSE doesn't need special lifespan - it creates
    # task groups per-request in connect_sse())
    sse_app = mcp.sse_app()

    # Add SSE routes to the http app (preserving its lifespan)
    for route in sse_app.routes:
        http_app.routes.append(route)

    config = uvicorn.Config(
        http_app,
        host=mcp.settings.host,
        port=mcp.settings.port,
        log_level=mcp.settings.log_level.lower(),
    )
    server = uvicorn.Server(config)
    await server.serve()


if __name__ == "__main__":
    transport = "stdio"

    if "--sse" in sys.argv:
        transport = "sse"
    elif "--http" in sys.argv or "--streamable-http" in sys.argv:
        transport = "streamable-http"
    elif "--combined" in sys.argv:
        # Run both SSE and streamable-http transports simultaneously
        print("Starting combined server with SSE (/sse, /messages/) and streamable-http (/mcp) endpoints...")
        anyio.run(run_combined_async)
        sys.exit(0)

    mcp.run(transport=transport)