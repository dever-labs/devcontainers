#!/usr/bin/env python3
"""A stand-in for Ollama on 127.0.0.1:11434: lists the models passed as arguments, nothing else."""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

MODELS = sys.argv[1:]


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/api/tags":
            self.send_error(404)
            return
        body = json.dumps({"models": [{"name": m} for m in MODELS]}, separators=(",", ":")).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", 11434), Handler).serve_forever()
