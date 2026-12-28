{pkgs, ...}: let
  rigAi = pkgs.writeScriptBin "rig-ai" ''
    #!${pkgs.python3}/bin/python3
    import json
    import os
    import sys
    import threading
    import time
    from http.client import HTTPConnection, HTTPSConnection
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
    from urllib.error import HTTPError, URLError
    from urllib.parse import quote, urlsplit
    from urllib.request import Request, urlopen

    LLAMA = os.environ.get("RIG_LLAMA_URL", "http://127.0.0.1:11434").rstrip("/")
    COMFYUI = os.environ.get("RIG_COMFYUI_URL", "http://127.0.0.1:8188").rstrip("/")
    BACKENDS = {"llama": LLAMA, "comfyui": COMFYUI}
    ACTIVE_STATES = {"loaded", "loading", "sleeping"}
    SWITCH_TIMEOUT = float(os.environ.get("RIG_AI_SWITCH_TIMEOUT", "60"))
    PROXY_TIMEOUT = float(os.environ.get("RIG_AI_PROXY_TIMEOUT", "3600"))
    HOP_BY_HOP = {
        "authorization",
        "connection",
        "content-length",
        "host",
        "keep-alive",
        "proxy-authenticate",
        "proxy-authorization",
        "te",
        "trailers",
        "transfer-encoding",
        "upgrade",
    }

    STATE = threading.Condition()
    OWNER = None
    ACTIVE = {"llama": 0, "comfyui": 0}
    SWITCHING = False


    def time_left(deadline):
        return deadline - time.monotonic()


    def call(method, url, body=None, timeout=30):
        data = None
        headers = {}
        if body is not None:
            data = json.dumps(body).encode()
            headers["Content-Type"] = "application/json"
        req = Request(url, data=data, headers=headers, method=method)
        with urlopen(req, timeout=timeout) as response:
            raw = response.read()
        if not raw:
            return None
        try:
            return json.loads(raw)
        except json.JSONDecodeError:
            return raw.decode(errors="replace")


    def llama_ps():
        try:
            data = call("GET", LLAMA + "/models", timeout=5)
        except Exception:
            return []
        models = []
        for model in (data or {}).get("data", []):
            name = model.get("id")
            status = (model.get("status") or {}).get("value")
            if name and status in ACTIVE_STATES:
                models.append(name)
        return models


    def free_llama(timeout=60):
        deadline = time.monotonic() + max(0.0, timeout)
        names = llama_ps()
        for name in names:
            remaining = time_left(deadline)
            if remaining <= 0:
                break
            try:
                call(
                    "POST",
                    LLAMA + "/models/unload?wait=1",
                    {"model": name},
                    timeout=remaining,
                )
            except Exception:
                pass
        while time_left(deadline) > 0:
            if not llama_ps():
                return {"ok": True, "unloaded": names}
            time.sleep(min(0.5, max(0.0, time_left(deadline))))
        remaining_models = llama_ps()
        if not remaining_models:
            return {"ok": True, "unloaded": names}
        return {"ok": False, "unloaded": names, "remaining": remaining_models}


    def free_comfyui(timeout=30):
        try:
            try:
                call(
                    "POST",
                    COMFYUI + "/free",
                    {"unload_models": True, "free_memory": True},
                    timeout=timeout,
                )
            except HTTPError:
                call("POST", COMFYUI + "/free", None, timeout=timeout)
            return {"ok": True}
        except URLError as exc:
            if isinstance(exc.reason, ConnectionRefusedError):
                return {"ok": True, "skipped": "not running"}
            return {"ok": False, "error": str(exc)}
        except Exception as exc:
            return {"ok": False, "error": str(exc)}


    def comfyui_busy():
        try:
            data = call("GET", COMFYUI + "/queue", timeout=5)
        except Exception:
            return False
        if not isinstance(data, dict):
            return False
        return bool(data.get("queue_running") or data.get("queue_pending"))


    def wait_comfyui_idle(deadline):
        while comfyui_busy():
            remaining = time_left(deadline)
            if remaining <= 0:
                return False
            time.sleep(min(0.25, remaining))
        return True


    def llama_busy():
        for name in llama_ps():
            try:
                slots = call(
                    "GET",
                    LLAMA + "/slots?model=" + quote(name, safe="") + "&autoload=false",
                    timeout=5,
                )
            except Exception:
                continue
            if isinstance(slots, list) and any(
                slot.get("is_processing") for slot in slots if isinstance(slot, dict)
            ):
                return True
        return False


    def wait_llama_idle(deadline):
        while True:
            remaining = time_left(deadline)
            if remaining <= 0:
                return False
            if not llama_busy():
                return True
            time.sleep(min(0.25, remaining))


    def wait_active_zero(target, deadline):
        with STATE:
            while ACTIVE[target] > 0:
                remaining = time_left(deadline)
                if remaining <= 0:
                    return False
                STATE.wait(min(0.25, remaining))
            return True


    def perform_switch(target, deadline):
        if time_left(deadline) <= 0:
            return False, {"ok": False, "error": "busy"}
        if target == "llama":
            if not wait_active_zero("comfyui", deadline):
                return False, {"ok": False, "error": "comfyui busy"}
            if not wait_comfyui_idle(deadline):
                return False, {"ok": False, "error": "comfyui busy"}
            remaining = time_left(deadline)
            if remaining <= 0:
                return False, {"ok": False, "error": "comfyui busy"}
            result = free_comfyui(timeout=min(30.0, remaining))
            if not result.get("ok", False):
                return False, {"ok": False, "comfyui": result}
            return True, None
        if not wait_active_zero("llama", deadline):
            return False, {"ok": False, "error": "llama busy"}
        if not wait_llama_idle(deadline):
            return False, {"ok": False, "error": "llama busy"}
        remaining = time_left(deadline)
        if remaining <= 0:
            return False, {"ok": False, "error": "llama busy"}
        result = free_llama(timeout=remaining)
        if not result.get("ok", False):
            return False, {"ok": False, "llama": result}
        return True, None


    def acquire(target):
        global OWNER, SWITCHING
        deadline = time.monotonic() + SWITCH_TIMEOUT
        while True:
            with STATE:
                while SWITCHING:
                    remaining = time_left(deadline)
                    if remaining <= 0:
                        return 503, {"ok": False, "error": "busy"}
                    STATE.wait(min(0.25, remaining))
                if OWNER == target:
                    ACTIVE[target] += 1
                    return 204, None
                SWITCHING = True
            ok, payload = perform_switch(target, deadline)
            with STATE:
                SWITCHING = False
                if ok:
                    OWNER = target
                    ACTIVE[target] += 1
                STATE.notify_all()
            if ok:
                return 204, None
            return 503, payload


    def release(target):
        with STATE:
            if ACTIVE[target] > 0:
                ACTIVE[target] -= 1
            STATE.notify_all()


    def busy_result():
        return {
            "llama": {"ok": False, "error": "busy"},
            "comfyui": {"ok": False, "error": "busy"},
        }


    def free_all():
        global OWNER, SWITCHING
        deadline = time.monotonic() + SWITCH_TIMEOUT
        with STATE:
            while SWITCHING:
                remaining = time_left(deadline)
                if remaining <= 0:
                    return busy_result()
                STATE.wait(min(0.25, remaining))
            SWITCHING = True
        result = None
        try:
            with STATE:
                while ACTIVE["llama"] > 0 or ACTIVE["comfyui"] > 0:
                    remaining = time_left(deadline)
                    if remaining <= 0:
                        return busy_result()
                    STATE.wait(min(0.25, remaining))
            remaining = max(0.0, time_left(deadline))
            result = {
                "llama": free_llama(timeout=remaining),
                "comfyui": free_comfyui(timeout=min(30.0, max(1.0, remaining))),
            }
            return result
        finally:
            with STATE:
                SWITCHING = False
                if result is not None and all(
                    result[name].get("ok", False) for name in ("llama", "comfyui")
                ):
                    OWNER = None
                STATE.notify_all()


    def read_request_body(handler):
        encoding = handler.headers.get("Transfer-Encoding", "").lower()
        if "chunked" in encoding:
            parts = []
            while True:
                line = handler.rfile.readline(65537)
                if not line:
                    raise ValueError("truncated chunked body")
                size_text = line.split(b";", 1)[0].strip()
                size = int(size_text, 16)
                if size == 0:
                    while True:
                        trailer = handler.rfile.readline(65537)
                        if trailer in (b"\r\n", b"\n", b""):
                            break
                    break
                data = handler.rfile.read(size)
                if len(data) != size:
                    raise ValueError("truncated chunk")
                parts.append(data)
                if handler.rfile.read(2) != b"\r\n":
                    raise ValueError("invalid chunk terminator")
            return b"".join(parts)
        length = handler.headers.get("Content-Length")
        if length is not None:
            size = int(length)
            data = handler.rfile.read(size)
            if len(data) != size:
                raise ValueError("truncated request body")
            return data
        if handler.command in ("POST", "PUT", "PATCH"):
            return b""
        return None


    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def send_json(self, code, payload):
            raw = json.dumps(payload).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def send_empty(self, code):
            self.send_response(code)
            self.send_header("Content-Length", "0")
            self.end_headers()

        def handle_acquire(self, target):
            if target not in BACKENDS:
                self.send_json(404, {"error": "not found"})
                return
            code, payload = acquire(target)
            if code == 204:
                release(target)
            if payload is None:
                self.send_empty(code)
            else:
                self.send_json(code, payload)

        def proxy_request(self, target, base_url):
            try:
                body = read_request_body(self)
            except Exception as exc:
                self.send_json(400, {"error": f"invalid request body: {exc}"})
                return
            code, payload = acquire(target)
            if code != 204:
                self.send_json(code, payload)
                return
            upstream = None
            started = False
            try:
                headers = {}
                for key, value in self.headers.items():
                    if key.lower() in HOP_BY_HOP:
                        continue
                    headers[key] = value
                if body is not None:
                    headers["Content-Length"] = str(len(body))
                parsed = urlsplit(base_url)
                connection_class = HTTPSConnection if parsed.scheme == "https" else HTTPConnection
                port = parsed.port or (443 if parsed.scheme == "https" else 80)
                upstream = connection_class(parsed.hostname, port, timeout=PROXY_TIMEOUT)
                upstream.request(self.command, self.path, body=body, headers=headers)
                response = upstream.getresponse()
                self.send_response(response.status, response.reason)
                for key, value in response.getheaders():
                    lower = key.lower()
                    if lower in HOP_BY_HOP or lower in ("server", "date", "content-length"):
                        continue
                    self.send_header(key, value)
                length = response.getheader("Content-Length")
                if length is not None:
                    self.send_header("Content-Length", length)
                self.send_header("Connection", "close")
                self.end_headers()
                started = True
                self.close_connection = True
                if self.command != "HEAD" and response.status not in (204, 304):
                    while True:
                        chunk = response.read1(65536)
                        if not chunk:
                            break
                        self.wfile.write(chunk)
                        self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                pass
            except Exception as exc:
                sys.stderr.write("rig-ai: proxy %s failed: %s\n" % (target, exc))
                if not started:
                    self.send_json(502, {"error": "upstream unavailable"})
            finally:
                if upstream is not None:
                    upstream.close()
                release(target)
                self.close_connection = True

        def do_GET(self):
            backend = self.headers.get("X-Rig-Backend")
            if backend in BACKENDS:
                self.proxy_request(backend, BACKENDS[backend])
            elif self.path == "/acquire/llama":
                self.handle_acquire("llama")
            elif self.path == "/acquire/comfyui":
                self.handle_acquire("comfyui")
            else:
                self.send_json(404, {"error": "not found"})

        def do_POST(self):
            backend = self.headers.get("X-Rig-Backend")
            if backend in BACKENDS:
                self.proxy_request(backend, BACKENDS[backend])
            elif self.path == "/free":
                result = free_all()
                status = 200 if all(result[name].get("ok", False) for name in ("llama", "comfyui")) else 503
                self.send_json(status, result)
            elif self.path == "/acquire/llama":
                self.handle_acquire("llama")
            elif self.path == "/acquire/comfyui":
                self.handle_acquire("comfyui")
            else:
                self.send_json(404, {"error": "not found"})

        def log_message(self, fmt, *args):
            sys.stderr.write("%s %s\n" % (self.address_string(), fmt % args))


    def serve():
        port = int(os.environ.get("RIG_AI_PORT", "8190"))
        ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()


    def main():
        args = sys.argv[1:]
        if not args or args[0] == "status":
            print(json.dumps({"llama": llama_ps()}))
        elif args[0] == "server":
            serve()
        elif args[0] == "free":
            target = args[1] if len(args) > 1 else "all"
            if target == "llama":
                result = free_llama()
            elif target == "comfyui":
                result = free_comfyui()
            elif target == "all":
                result = free_all()
            else:
                sys.stderr.write("usage: rig-ai [status|free [llama|comfyui|all]|server]\n")
                sys.exit(2)
            print(json.dumps(result))
            ok = result["llama"].get("ok") and result["comfyui"].get("ok") if target == "all" else result.get("ok", False)
            if not ok:
                sys.exit(1)
        else:
            sys.stderr.write("usage: rig-ai [status|free [llama|comfyui|all]|server]\n")
            sys.exit(2)


    if __name__ == "__main__":
        main()
  '';
in {
  home.packages = [rigAi];

  systemd.user.services.rig-ai-api = {
    Unit.Description = "Rig inference model eviction API";
    Service = {
      ExecStart = "${rigAi}/bin/rig-ai server";
      Restart = "on-failure";
      RestartSec = "3s";
    };
    Install.WantedBy = ["default.target"];
  };
}
