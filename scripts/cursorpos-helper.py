#!/usr/bin/env python3
import os
import socket
import sys
import time
from pathlib import Path


def socket_candidates():
    runtime_dir = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")

    if signature:
        yield runtime_dir / "hypr" / signature / ".socket.sock"

    hypr_dir = runtime_dir / "hypr"
    if not hypr_dir.exists():
        return

    dirs = sorted(
        (path for path in hypr_dir.iterdir() if path.is_dir()),
        key=lambda path: path.stat().st_mtime,
        reverse=True,
    )
    for path in dirs:
        yield path / ".socket.sock"


def request_cursorpos(sock_path):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(0.25)
        sock.connect(str(sock_path))
        sock.sendall(b"cursorpos")

        chunks = []
        while True:
            chunk = sock.recv(256)
            if not chunk:
                break
            chunks.append(chunk)

    return b"".join(chunks).decode("utf-8", errors="replace").strip()


def read_cursorpos():
    last_error = None
    for sock_path in socket_candidates():
        if not sock_path.exists():
            continue

        try:
            return request_cursorpos(sock_path)
        except OSError as error:
            last_error = error

    if last_error is not None:
        raise last_error
    raise FileNotFoundError("Hyprland IPC socket was not found")


def main():
    try:
        interval = float(sys.argv[1]) if len(sys.argv) > 1 else 0.16
    except ValueError:
        interval = 0.16

    interval = max(0.08, min(1.0, interval))
    parent_pid = os.getppid()
    last_value = ""
    last_error_at = 0.0

    while True:
        if parent_pid > 1 and os.getppid() != parent_pid:
            return 0

        try:
            value = read_cursorpos()
            if value and value != last_value:
                print(value, flush=True)
                last_value = value
        except BrokenPipeError:
            return 0
        except Exception as error:
            now = time.monotonic()
            if now - last_error_at > 5:
                try:
                    print(f"cut-pet cursor helper: {error}", file=sys.stderr, flush=True)
                except BrokenPipeError:
                    return 0
                last_error_at = now

        time.sleep(interval)


if __name__ == "__main__":
    main()
