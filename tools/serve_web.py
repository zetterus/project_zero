#!/usr/bin/env python3
"""Local HTTP server for testing Godot 4 Web exports."""
from http import server
from pathlib import Path
import os

WEB_EXPORT_DIR = Path(__file__).resolve().parent.parent / "game" / "export" / "web"


class NoCacheHandler(server.SimpleHTTPRequestHandler):
    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-store, must-revalidate")
        super().end_headers()


if __name__ == "__main__":
    if not WEB_EXPORT_DIR.exists():
        WEB_EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    os.chdir(WEB_EXPORT_DIR)
    print(f"Serving {WEB_EXPORT_DIR} at http://localhost:8000")
    server.test(HandlerClass=NoCacheHandler, port=8000)
