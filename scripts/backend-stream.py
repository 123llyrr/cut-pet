#!/usr/bin/env python3
import json
import hashlib
import os
import selectors
import socket
import stat
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request


def write_delta(text):
    if not text:
        return
    print(json.dumps({"event": {"delta": {"type": "text_delta", "text": text}}}, ensure_ascii=False), flush=True)


class DeltaEmitter:
    def __init__(self, max_delay=0.035, max_chars=96):
        self.max_delay = max_delay
        self.max_chars = max_chars
        self.buffer = []
        self.size = 0
        self.last_flush = time.monotonic()
        self.lock = threading.Lock()

    def emit(self, text, force=False):
        if not text:
            return
        with self.lock:
            self.buffer.append(text)
            self.size += len(text)
            elapsed = time.monotonic() - self.last_flush
            if force or self.size >= self.max_chars or elapsed >= self.max_delay or "\n" in text:
                self._flush_locked()

    def flush(self):
        with self.lock:
            self._flush_locked()

    def _flush_locked(self):
        if not self.buffer:
            return
        text = "".join(self.buffer)
        self.buffer = []
        self.size = 0
        self.last_flush = time.monotonic()
        write_delta(text)


def fail(message, code=1):
    print(message, file=sys.stderr, flush=True)
    return code


def read_json_line(stream, timeout_seconds):
    deadline = time.monotonic() + timeout_seconds
    selector = selectors.DefaultSelector()
    selector.register(stream, selectors.EVENT_READ)
    try:
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            if not selector.select(remaining):
                break
            line = stream.readline()
            if not line:
                time.sleep(0.02)
                continue
            try:
                return json.loads(line)
            except json.JSONDecodeError:
                continue
    finally:
        try:
            selector.unregister(stream)
        except Exception:
            pass
    raise TimeoutError("timed out waiting for backend response")


def jsonrpc_send(process, payload):
    process.stdin.write(json.dumps(payload, separators=(",", ":"), ensure_ascii=False) + "\n")
    process.stdin.flush()


def run_codex(prompt, cwd, extra_dirs):
    emitter = DeltaEmitter()
    process = subprocess.Popen(
        ["codex", "app-server", "--listen", "stdio://"],
        cwd=cwd,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
    )
    try:
        jsonrpc_send(process, {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {
                "clientInfo": {"name": "cut-pet", "version": "0.1"},
                "capabilities": {"experimentalApi": True},
            },
        })
        init = read_json_line(process.stdout, 10)
        if "error" in init:
            return fail("Codex 初始化失败：" + init["error"].get("message", "unknown"))

        jsonrpc_send(process, {"jsonrpc": "2.0", "method": "initialized"})
        jsonrpc_send(process, {
            "jsonrpc": "2.0",
            "id": 2,
            "method": "thread/start",
            "params": {
                "cwd": cwd,
                "approvalPolicy": "never",
                "sandbox": "workspace-write",
                "ephemeral": True,
            },
        })

        thread_id = ""
        deadline = time.time() + 20
        while time.time() < deadline:
            message = read_json_line(process.stdout, 5)
            if message.get("id") == 2:
                if "error" in message:
                    return fail("Codex 会话创建失败：" + message["error"].get("message", "unknown"))
                thread_id = message.get("result", {}).get("thread", {}).get("id", "")
                break
        if not thread_id:
            return fail("Codex 会话创建超时。")

        jsonrpc_send(process, {
            "jsonrpc": "2.0",
            "id": 3,
            "method": "turn/start",
            "params": {
                "threadId": thread_id,
                "cwd": cwd,
                "approvalPolicy": "never",
                "input": [{"type": "text", "text": prompt}],
            },
        })

        saw_text = False
        while True:
            message = read_json_line(process.stdout, 180)
            if message.get("id") == 3 and "error" in message:
                return fail("Codex 调用失败：" + message["error"].get("message", "unknown"))
            method = message.get("method")
            params = message.get("params", {})
            if method == "item/agentMessage/delta":
                saw_text = True
                emitter.emit(params.get("delta", ""))
            elif method == "item/completed":
                item = params.get("item", {})
                if item.get("type") == "agentMessage" and not saw_text:
                    emitter.emit(item.get("text", ""), force=True)
            elif method == "turn/completed":
                emitter.flush()
                return 0
            elif method == "thread/status/changed" and saw_text and params.get("status", {}).get("type") == "idle":
                emitter.flush()
                return 0
    finally:
        emitter.flush()
        process.terminate()
        try:
            process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            process.kill()


def free_port():
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.bind(("127.0.0.1", 0))
    port = sock.getsockname()[1]
    sock.close()
    return port


def runtime_dir():
    base = os.environ.get("XDG_RUNTIME_DIR")
    path = os.path.join(base, "cut-pet") if base else os.path.join("/tmp", f"cut-pet-{os.getuid()}")
    if os.path.islink(path):
        raise RuntimeError("cut-pet runtime directory must not be a symlink")
    os.makedirs(path, mode=0o700, exist_ok=True)
    info = os.stat(path)
    if info.st_uid != os.getuid():
        raise RuntimeError("cut-pet runtime directory is not owned by the current user")
    mode = stat.S_IMODE(info.st_mode)
    if mode & 0o077:
        os.chmod(path, mode & ~0o077)
        mode = stat.S_IMODE(os.stat(path).st_mode)
    if mode & 0o077:
        raise RuntimeError("cut-pet runtime directory is not private")
    return path


def opencode_state_path(cwd):
    digest = hashlib.sha1(os.path.abspath(cwd).encode("utf-8")).hexdigest()[:16]
    return os.path.join(runtime_dir(), f"opencode-server-{digest}.json")


def process_alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def load_json_file(path):
    try:
        with open(path, "r", encoding="utf-8") as handle:
            return json.load(handle)
    except Exception:
        return {}


def save_json_file(path, data):
    tmp_path = path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as handle:
        json.dump(data, handle, ensure_ascii=False)
    os.replace(tmp_path, path)


def request_json(url, data=None, timeout=30):
    body = None if data is None else json.dumps(data, ensure_ascii=False).encode("utf-8")
    request = urllib.request.Request(url, data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        text = response.read().decode("utf-8")
        if not text:
            return None
        return json.loads(text)


def print_json(data):
    print(json.dumps(data, ensure_ascii=False), flush=True)


def wait_for_http(url, timeout=10):
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            urllib.request.urlopen(url, timeout=1).close()
            return True
        except Exception:
            time.sleep(0.1)
    return False


def ensure_opencode_server(cwd):
    state_path = opencode_state_path(cwd)
    state = load_json_file(state_path)
    pid = int(state.get("pid") or 0)
    port = int(state.get("port") or 0)
    if pid > 1 and port > 0 and process_alive(pid):
        base = f"http://127.0.0.1:{port}"
        if wait_for_http(base + "/doc", 1.5):
            return base, pid
        try:
            os.kill(pid, 15)
        except OSError:
            pass

    port = free_port()
    base = f"http://127.0.0.1:{port}"
    process = subprocess.Popen(
        ["opencode", "serve", "--hostname", "127.0.0.1", "--port", str(port)],
        cwd=cwd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
        text=True,
    )
    save_json_file(state_path, {"pid": process.pid, "port": port, "cwd": cwd, "startedAt": time.time()})
    if not wait_for_http(base + "/doc", 12):
        try:
            process.terminate()
            process.wait(timeout=3)
        except Exception:
            try:
                process.kill()
            except Exception:
                pass
        try:
            os.unlink(state_path)
        except OSError:
            pass
        return "", 0
    return base, process.pid


def current_opencode_base(cwd):
    state = load_json_file(opencode_state_path(cwd))
    pid = int(state.get("pid") or 0)
    port = int(state.get("port") or 0)
    if pid <= 1 or port <= 0 or not process_alive(pid):
        return ""
    base = f"http://127.0.0.1:{port}"
    return base if wait_for_http(base + "/doc", 1.0) else ""


def model_label(model_id, provider_id="", variant=""):
    def title_word(word):
        lower = word.lower()
        if lower == "gpt":
            return "GPT"
        if lower in ("api", "ai"):
            return lower.upper()
        if lower.startswith("v") and lower[1:].isdigit():
            return lower.upper()
        return word[:1].upper() + word[1:]

    def provider_label(value):
        lower = value.lower()
        if lower == "openai":
            return "OpenAI"
        if lower == "anthropic":
            return "Anthropic"
        if lower == "google":
            return "Google"
        return title_word(value) if value else ""

    raw = str(model_id or "").strip()
    if not raw:
        return ""
    parts = raw.split("/")
    if len(parts) > 1 and not provider_id:
        provider_id = parts[0]
    model = parts[-1]
    if model.lower().startswith("gpt-"):
        label = "GPT-" + model[4:].upper()
    elif model.lower().startswith("o") and len(model) > 1 and model[1].isdigit():
        label = model.upper()
    else:
        words = [part for part in model.replace("_", "-").replace(".", "-").split("-") if part]
        if len(words) >= 4 and words[0] == "claude" and words[-2].isdigit() and words[-1].isdigit():
            label = " ".join(title_word(part) for part in words[:-2]) + " " + words[-2] + "." + words[-1]
        else:
            label = " ".join(title_word(part) for part in words)
    provider = provider_label(str(provider_id or "").strip())
    suffix = []
    if provider:
        suffix.append(provider)
    if variant:
        suffix.append(str(variant))
    return label + (" · " + " · ".join(suffix) if suffix else "")


def info_opencode(cwd):
    base = current_opencode_base(cwd)
    if not base:
        print_json({"backend": "opencode", "available": False})
        return 0
    try:
        sessions = request_json(base + "/session?directory=" + urllib.parse.quote(cwd), None, 5)
    except Exception as exc:
        print_json({"backend": "opencode", "available": False, "error": str(exc)})
        return 0
    latest = None
    for session in sessions if isinstance(sessions, list) else []:
        if not isinstance(session, dict):
            continue
        if latest is None or session.get("time", {}).get("updated", 0) > latest.get("time", {}).get("updated", 0):
            latest = session
    model = latest.get("model", {}) if latest else {}
    model_id = str(model.get("id", ""))
    provider_id = str(model.get("providerID", ""))
    variant = str(model.get("variant", ""))
    print_json({
        "backend": "opencode",
        "available": bool(model_id),
        "model": model_id,
        "provider": provider_id,
        "variant": variant,
        "modelLabel": model_label(model_id, provider_id, variant),
    })
    return 0


def run_opencode(prompt, cwd, extra_dirs):
    base, _server_pid = ensure_opencode_server(cwd)
    if not base:
        return fail("OpenCode server 启动超时。")
    emitter = DeltaEmitter()
    stop_event = threading.Event()
    done_event = threading.Event()
    error = []

    def event_reader(session_id):
        try:
            url = base + "/event?directory=" + urllib.parse.quote(cwd)
            with urllib.request.urlopen(url, timeout=240) as response:
                saw_text = False
                while not stop_event.is_set():
                    raw = response.readline()
                    if not raw:
                        continue
                    line = raw.decode("utf-8", errors="replace").strip()
                    if not line.startswith("data: "):
                        continue
                    try:
                        event = json.loads(line[6:])
                    except json.JSONDecodeError:
                        continue
                    props = event.get("properties", {})
                    if props.get("sessionID") != session_id:
                        continue
                    event_type = event.get("type")
                    if event_type == "message.part.delta" and props.get("field") == "text":
                        saw_text = True
                        emitter.emit(props.get("delta", ""))
                    elif event_type == "message.part.updated":
                        part = props.get("part", {})
                        if part.get("type") == "text" and part.get("metadata", {}).get("openai") and not saw_text:
                            emitter.emit(part.get("text", ""), force=True)
                    elif event_type == "session.idle" and saw_text:
                        done_event.set()
                        return
        except Exception as exc:
            error.append(str(exc))
            done_event.set()

    try:
        session = request_json(base + "/session?directory=" + urllib.parse.quote(cwd), {}, 30)
        session_id = session.get("id", "") if session else ""
        if not session_id:
            return fail("OpenCode 会话创建失败。")

        thread = threading.Thread(target=event_reader, args=(session_id,), daemon=True)
        thread.start()
        time.sleep(0.2)
        request_json(
            base + f"/session/{session_id}/prompt_async?directory=" + urllib.parse.quote(cwd),
            {"parts": [{"type": "text", "text": prompt}]},
            30,
        )
        if not done_event.wait(240):
            return fail("OpenCode 流式回复超时。")
        if error:
            return fail("OpenCode 事件流失败：" + error[0])
        emitter.flush()
        return 0
    finally:
        stop_event.set()
        emitter.flush()


def main(argv):
    if len(argv) >= 4 and argv[1] == "info":
        backend = argv[2]
        cwd = argv[3]
        if not os.path.isdir(cwd):
            cwd = os.path.expanduser("~")
        if backend == "opencode":
            return info_opencode(cwd)
        print_json({"backend": backend, "available": False})
        return 0
    if len(argv) < 4:
        return fail("usage: backend-stream.py <codex|opencode> <cwd> <prompt> [extra-dir ...]", 2)
    backend = argv[1]
    cwd = argv[2]
    prompt = argv[3]
    extra_dirs = argv[4:]
    if not os.path.isdir(cwd):
        cwd = os.path.expanduser("~")
    if backend == "codex":
        return run_codex(prompt, cwd, extra_dirs)
    if backend == "opencode":
        return run_opencode(prompt, cwd, extra_dirs)
    return fail("unsupported streaming backend: " + backend, 2)


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
