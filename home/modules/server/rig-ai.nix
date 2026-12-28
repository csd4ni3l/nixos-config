{pkgs, ...}: let
  rigAi = pkgs.writeScriptBin "rig-ai" ''
    #!${pkgs.python3}/bin/python3
    import json
    import os
    import sys
    import threading
    import time
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
    from urllib.error import HTTPError, URLError
    from urllib.request import Request, urlopen

    LLAMA = os.environ.get("RIG_LLAMA_URL", "http://127.0.0.1:11434")
    COMFYUI = os.environ.get("RIG_COMFYUI_URL", "http://127.0.0.1:8188")
    ACTIVE_STATES = {"loaded", "loading", "sleeping"}
    SWITCH_TIMEOUT = float(os.environ.get("RIG_AI_SWITCH_TIMEOUT", "60"))
    LOCK = threading.Lock()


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
        deadline = time.time() + timeout
        names = llama_ps()
        for name in names:
            remaining = deadline - time.time()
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
        while time.time() < deadline:
            if not llama_ps():
                return {"ok": True, "unloaded": names}
            time.sleep(0.5)
        remaining = llama_ps()
        if not remaining:
            return {"ok": True, "unloaded": names}
        return {"ok": False, "unloaded": names, "remaining": remaining}


    def free_comfyui():
        try:
            try:
                call(
                    "POST",
                    COMFYUI + "/free",
                    {"unload_models": True, "free_memory": True},
                    timeout=30,
                )
            except HTTPError:
                call("POST", COMFYUI + "/free", None, timeout=30)
            return {"ok": True}
        except URLError as exc:
            if isinstance(exc.reason, ConnectionRefusedError):
                return {"ok": True, "skipped": "not running"}
            return {"ok": False, "error": str(exc)}
        except Exception as exc:
            return {"ok": False, "error": str(exc)}


    def free_all():
        with LOCK:
            return {"llama": free_llama(), "comfyui": free_comfyui()}


    def comfyui_busy():
        try:
            data = call("GET", COMFYUI + "/queue", timeout=5)
        except Exception:
            return False
        if not isinstance(data, dict):
            return False
        return bool(data.get("queue_running") or data.get("queue_pending"))


    def wait_comfyui_idle(timeout):
        deadline = time.time() + timeout
        while comfyui_busy():
            remaining = deadline - time.time()
            if remaining <= 0:
                return False
            time.sleep(min(0.5, remaining))
        return True


    def acquire_llama():
        deadline = time.time() + SWITCH_TIMEOUT
        if not LOCK.acquire(timeout=SWITCH_TIMEOUT):
            return 503, {"ok": False, "error": "busy"}
        try:
            remaining = deadline - time.time()
            if remaining <= 0 or not wait_comfyui_idle(remaining):
                return 503, {"ok": False, "error": "comfyui busy"}
            result = free_comfyui()
            if not result.get("ok", False):
                return 503, {"ok": False, "comfyui": result}
            return 204, None
        finally:
            LOCK.release()


    def acquire_comfyui():
        deadline = time.time() + SWITCH_TIMEOUT
        if not LOCK.acquire(timeout=SWITCH_TIMEOUT):
            return 503, {"ok": False, "error": "busy"}
        try:
            remaining = deadline - time.time()
            if remaining <= 0:
                return 503, {"ok": False, "error": "busy"}
            result = free_llama(timeout=remaining)
            if not result.get("ok", False):
                return 503, {"ok": False, "llama": result}
            return 204, None
        finally:
            LOCK.release()


    class Handler(BaseHTTPRequestHandler):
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
            if target == "llama":
                code, payload = acquire_llama()
            elif target == "comfyui":
                code, payload = acquire_comfyui()
            else:
                self.send_json(404, {"error": "not found"})
                return
            if payload is None:
                self.send_empty(code)
            else:
                self.send_json(code, payload)

        def do_GET(self):
            if self.path == "/acquire/llama":
                self.handle_acquire("llama")
            elif self.path == "/acquire/comfyui":
                self.handle_acquire("comfyui")
            else:
                self.send_json(404, {"error": "not found"})

        def do_POST(self):
            if self.path == "/free":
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
                with LOCK:
                    result = free_llama()
            elif target == "comfyui":
                with LOCK:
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
