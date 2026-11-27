"""Serve the Flutter release build locally, optionally as a background process."""
import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--port", type=int, default=8877)
parser.add_argument("--background", action="store_true")
args = parser.parse_args()

if not (ROOT / "build/web/index.html").exists():
    raise SystemExit("Run `mise exec -- flutter build web --release` first.")

if args.background:
    logs = ROOT / "build/preview.log"
    with logs.open("a") as output:
        process = subprocess.Popen(
            [sys.executable, str(Path(__file__).resolve()), "--port", str(args.port)],
            cwd=ROOT,
            stdout=output,
            stderr=output,
            start_new_session=True,
        )
    print(f"Preview: http://127.0.0.1:{args.port} (PID {process.pid})")
else:
    handler = partial(SimpleHTTPRequestHandler, directory=str(ROOT / "build/web"))
    server = ThreadingHTTPServer(("127.0.0.1", args.port), handler)
    print(f"Preview: http://127.0.0.1:{args.port}", flush=True)
    server.serve_forever()
