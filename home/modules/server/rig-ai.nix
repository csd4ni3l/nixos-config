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
        names = llama_ps()
        for name in names:
            try:
                call(
                    "POST",
                    LLAMA + "/models/unload?wait=1",
                    {"model": name},
                    timeout=60,
                )
            except Exception:
                pass
        deadline = time.time() + timeout
        while time.time() < deadline:
            remaining = llama_ps()
            if not remaining:
                return {"ok": True, "unloaded": names}
            time.sleep(0.5)
        return {"ok": False, "unloaded": names, "remaining": llama_ps()}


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


    class Handler(BaseHTTPRequestHandler):
        def send_json(self, code, payload):
            raw = json.dumps(payload).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self):
            self.send_json(404, {"error": "not found"})

        def do_POST(self):
            if self.path == "/free":
                result = free_all()
                status = 200 if all(result[name].get("ok", False) for name in ("llama", "comfyui")) else 503
                self.send_json(status, result)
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
