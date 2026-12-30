# Plays GitHub for the update test: serves one file as release 9.9.9. Arguments: port, file, name of the asset, "good" or "bad" checksum
import functools, hashlib, http.server, json, os, sys
port, path, name, kind = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]
h = hashlib.sha256()
with open(path, "rb") as f:
    while b := f.read(1 << 22): h.update(b)
digest = h.hexdigest() if kind == "good" else "0" * 64
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        if self.path == "/latest.json":
            b = json.dumps({"tag_name": "v9.9.9", "assets": [{"name": name, "size": os.path.getsize(path), "digest": "sha256:" + digest,
                "browser_download_url": f"http://127.0.0.1:{port}/file"}]}).encode()
            self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
        else:
            self.send_header("Content-Length", str(os.path.getsize(path))); self.end_headers()
            with open(path, "rb") as f:
                while b := f.read(1 << 20): self.wfile.write(b)
    def log_message(self, *a): pass
print("serving", digest, flush=True)
http.server.HTTPServer(("127.0.0.1", port), H).serve_forever()
