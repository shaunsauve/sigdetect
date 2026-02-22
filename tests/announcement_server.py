#!/usr/bin/env python3
"""
Simple local announcement API server for testing.

Usage:
    python3 tests/announcement_server.py [port]

Default port: 8000

Then point the app to: http://localhost:8000/api/announcement
"""

import json
import gzip
import sys
from http.server import HTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse


class AnnouncementHandler(BaseHTTPRequestHandler):
    """Handle announcement API requests."""

    def do_POST(self):
        """Handle POST requests to /api/announcement."""
        if self.path != '/api/announcement':
            self.send_error(404, 'Not Found')
            return

        # Parse request
        content_length = int(self.headers.get('Content-Length', 0))
        body = self.rfile.read(content_length)

        # Decompress if gzipped
        if self.headers.get('Content-Encoding') == 'gzip':
            try:
                body = gzip.decompress(body)
            except Exception as e:
                self.send_error(400, f'Failed to decompress gzip: {e}')
                return

        # Parse JSON
        try:
            payload = json.loads(body.decode('utf-8'))
        except Exception as e:
            self.send_error(400, f'Invalid JSON: {e}')
            return

        # Log request
        print(f'\n[REQUEST] POST {self.path}')
        print(f'  installation_id: {payload.get("installation_id")}')
        print(f'  invocation_count: {payload.get("invocation_count")}')
        print(f'  searches: {payload.get("searches")}')
        print(f'  app_version: {payload.get("app_version")}')
        print(f'  app_build: {payload.get("app_build")}')
        print(f'  platform: {payload.get("platform")}')
        print(f'  device_model: {payload.get("device_model")}')
        print(f'  os_version: {payload.get("os_version")}')
        if 'lat' in payload:
            print(f'  location: ({payload.get("lat")}, {payload.get("lon")})')
        if 'wifi_ssid' in payload:
            print(f'  wifi_ssid: {payload.get("wifi_ssid")}')

        # Send response
        response = {
            'html': '<p>Test announcement from local server</p>',
            'show_dialog': True,
        }

        response_body = json.dumps(response).encode('utf-8')

        # Compress if requested
        if self.headers.get('Accept-Encoding', '').find('gzip') != -1:
            response_body = gzip.compress(response_body)
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Encoding', 'gzip')
            self.send_header('Content-Length', len(response_body))
            self.end_headers()
        else:
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', len(response_body))
            self.end_headers()

        self.wfile.write(response_body)
        print(f'[RESPONSE] 200 OK')

    def log_message(self, format, *args):
        """Suppress default logging."""
        pass


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
    server = HTTPServer(('localhost', port), AnnouncementHandler)
    print(f'Announcement API server running on http://localhost:{port}/api/announcement')
    print('Press Ctrl+C to stop\n')
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print('\nShutdown.')
        server.shutdown()


if __name__ == '__main__':
    main()
