"""Serves build/web for local testing with single-page-app fallback: any path that is not a file
returns index.html, so deep links such as /admin/reports?status=SUBMITTED work on reload
(production servers need the same rule, e.g. nginx `try_files $uri /index.html`).

Usage: python3 tool/serve_web.py [port] [directory]   (defaults: 5174, build/web)
"""
import functools
import http.server
import os
import sys

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 5174
ROOT = os.path.abspath(sys.argv[2] if len(sys.argv) > 2 else 'build/web')


class SpaHandler(http.server.SimpleHTTPRequestHandler):
    def send_head(self):
        path = self.translate_path(self.path)
        if not os.path.exists(path) or (os.path.isdir(path) and not os.path.exists(os.path.join(path, 'index.html'))):
            self.path = '/index.html'
        return super().send_head()

    def end_headers(self):
        # Never cache during testing, so a rebuilt app is always loaded.
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()


handler = functools.partial(SpaHandler, directory=ROOT)
with http.server.ThreadingHTTPServer(('127.0.0.1', PORT), handler) as server:
    print(f'Serving {ROOT} on http://localhost:{PORT}', flush=True)
    server.serve_forever()
