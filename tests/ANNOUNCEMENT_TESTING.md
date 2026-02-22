# Announcement API Testing Guide

## Quick Start

### 1. Start Local Test Server

```bash
python3 tests/announcement_server.py
```

Output:
```
Announcement API server running on http://localhost:8000/api/announcement
Press Ctrl+C to stop
```

### 2. Run App with Local Endpoint

In a separate terminal, run the app pointing to the local server:

```bash
ANNOUNCEMENT_ENDPOINT=http://localhost:8000/api/announcement flutter run
```

### 3. Observe Behavior

On app startup:
- The app will fetch the announcement from your local server
- You'll see a log in the server terminal showing the request payload (installation ID, searches, device info, etc.)
- The server responds with test HTML content and `show_dialog: true`
- The app should display a startup dialog with the announcement HTML

**Dialog appears only once per unique content hash** — restart the app to see if dialog deduplication works correctly.

---

## Testing Scenarios

### Scenario 1: Successful Fetch & Dialog Display

**Setup:** Local server running

**Expected:**
- Server logs the POST request with full payload
- App displays dialog with test announcement
- Dialog only shows once (subsequent launches use cached content)

### Scenario 2: Server Unavailable → Cache Fallback

**Setup:** Kill the local server, then restart the app

**Expected:**
- App fails to reach server (logs error silently)
- Falls back to cached announcement from previous run
- If no cache exists, app continues normally (no announcement)

### Scenario 3: Empty/No Announcement

Edit `tests/announcement_server.py` line 67:

```python
response = {
    'html': '',
    'show_dialog': False,
}
```

Restart server and app. Dialog should not appear.

### Scenario 4: Gzip Compression (Release Build)

Build release APK:

```bash
ANNOUNCEMENT_ENDPOINT=http://your-server.com/api/announcement flutter build apk --release
```

The app will:
- Send gzip-compressed request payload
- Expect gzip-compressed response
- Local test server handles this automatically

---

## Request Payload Structure

The app sends this payload on each invocation:

```json
{
  "installation_id": "550e8400-e29b-41d4-a716-446655440000",
  "invocation_count": 5,
  "searches": ["device1", "my-tag"],
  "app_version": "1.0.0",
  "app_build": 16,
  "platform": "android",
  "os_version": "13",
  "device_model": "Pixel 6",
  "device_manufacturer": "Google",
  "lat": 37.77,
  "lon": -122.41,
  "wifi_ssid": "MyNetwork",
  "wifi_bssid": "aa:bb:cc:dd:ee:ff"
}
```

**Note:** `lat`, `lon`, `wifi_ssid`, `wifi_bssid` are optional (collected with permission).

---

## Response Contract

Server must respond with HTTP 200 and JSON:

```json
{
  "html": "<p>Your announcement content here</p>",
  "show_dialog": true
}
```

- `html` (string): HTML to display in dialog or announcement panel
- `show_dialog` (bool): If true, show as startup dialog; if false, cached silently

---

## Production Deployment

When ready for production:

1. **Replace endpoint:**
   ```bash
   flutter run \
     --dart-define=ANNOUNCEMENT_ENDPOINT=https://your-api.com/api/announcement
   ```

2. **Build release APK/AAB:**
   ```bash
   flutter build apk --release \
     --dart-define=ANNOUNCEMENT_ENDPOINT=https://your-api.com/api/announcement
   ```

3. **Verify backend handles:**
   - Gzip compression (requests & responses)
   - 10-second timeout (app will fail gracefully)
   - 200 OK response with valid JSON
   - Graceful fallback for errors (app caches last successful response)

---

## Privacy Considerations

The app collects and sends:
- **Always:** installation ID, invocation count, search history, app/OS version, device model
- **Optional (if permissions granted):** Approximate GPS location (0.01° precision ≈ 1km), WiFi SSID/BSSID

**Your backend should:**
- Only store data needed for announcement delivery
- Document this data collection in your privacy policy
- Implement data retention policies
- Ensure secure transmission (HTTPS only in production)
