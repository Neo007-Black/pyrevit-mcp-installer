"""Edit the desktop apps' shared MCP tables with the bundled Python runtime."""

import base64
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import tomllib


def parse(data):
    config = tomllib.loads(data.decode("utf-8-sig"))
    servers = config.get("mcp_servers", {})
    if not isinstance(servers, dict):
        raise ValueError("Expected an mcp_servers table in config.toml.")
    return config


def without_server(data, name, expected):
    # Only remove a standalone table. Parsing the result protects unrelated
    # settings even if a multiline string contains something like a header.
    header = re.compile(rb"(?m)^[ \t]*\[{1,2}[^\r\n]*")
    matches = list(header.finditer(data))
    for i, match in enumerate(matches):
        if name.encode() not in match.group():
            continue
        end = matches[i + 1].start() if i + 1 < len(matches) else len(data)
        # Comments above the following table may describe that table.
        block = data[match.start():end].splitlines(keepends=True)
        while block and (not block[-1].strip() or block[-1].lstrip().startswith(b"#")):
            end -= len(block.pop())
        candidate = data[:match.start()] + data[end:]
        try:
            if parse(candidate) == expected:
                return candidate
        except tomllib.TOMLDecodeError:
            continue
    raise ValueError(f"Cannot safely remove '{name}'. Remove it in Settings > MCP servers.")


def edit(path, operation, server):
    original = path.read_bytes() if path.exists() else b""
    config = parse(original)
    servers = config.get("mcp_servers", {})
    if operation == "list":
        return {"names": list(servers)}

    name = server["Name"]
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", name):
        raise ValueError("Invalid MCP server name.")
    if operation == "add":
        if name in servers:
            return {"changed": False}
        entry = {"command": server["Command"], "args": server["Args"]}
        config.setdefault("mcp_servers", {})[name] = entry
        lines = [f"[mcp_servers.{name}]"]
        lines.extend(f"{key} = {json.dumps(value, ensure_ascii=False)}" for key, value in entry.items())
        newline = b"\r\n" if b"\r\n" in original else b"\n"
        updated = original
        if updated and not updated.endswith(b"\n"):
            updated += newline
        updated += newline.join(line.encode() for line in lines) + newline
    elif operation == "remove":
        if name not in servers:
            return {"changed": False}
        if "Command" in server and servers[name] != {"command": server["Command"], "args": server["Args"]}:
            raise ValueError(f"'{name}' was edited after setup. Review it in Settings > MCP servers.")
        del servers[name]
        if not servers and not re.search(rb"(?m)^[ \t]*\[\s*mcp_servers\s*\]", original):
            del config["mcp_servers"]
        updated = without_server(original, name, config)
    else:
        raise ValueError("Unknown config operation.")

    if parse(updated) != config:
        raise ValueError("Cannot safely edit this TOML layout. Use Settings > MCP servers.")
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        temp = Path(tmp.name)
    try:
        temp.write_bytes(updated)
        if (path.read_bytes() if path.exists() else b"") != original:
            raise ValueError("Configuration changed during setup. Close the desktop apps and retry.")
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)
    return {"changed": True}


if __name__ == "__main__":
    try:
        payload = json.loads(base64.b64decode(sys.argv[3])) if len(sys.argv) > 3 else None
        print(json.dumps(edit(Path(sys.argv[2]), sys.argv[1], payload)))
    except (OSError, ValueError) as exc:
        sys.exit(f"Cannot edit desktop MCP settings: {exc}")
