import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:network_info_plus/network_info_plus.dart';
import '../models/announcement.dart';
import '../main.dart' show appVersion, appBuild;

// For testing: set ANNOUNCEMENT_ENDPOINT env var, e.g. http://localhost:8000/api/announcement
// Production: Use actual endpoint URL
const String _kBaseUrl = String.fromEnvironment(
  'ANNOUNCEMENT_ENDPOINT',
  defaultValue: 'https://example.com/api/announcement',
);

class AnnouncementService {
  AnnouncementService._();

  static Future<Announcement?> checkForAnnouncement({
    required String installationId,
    required int invocationCount,
    required List<String> searches,
  }) async {
    try {
      final payload = await _buildPayload(
        installationId: installationId,
        invocationCount: invocationCount,
        searches: searches,
      );

      final jsonBody = jsonEncode(payload);

      http.Response response;
      if (kDebugMode) {
        response = await http
            .post(
              Uri.parse(_kBaseUrl),
              headers: {'Content-Type': 'application/json'},
              body: jsonBody,
            )
            .timeout(const Duration(seconds: 10));
      } else {
        final compressed = GZipCodec().encode(utf8.encode(jsonBody));
        response = await http
            .post(
              Uri.parse(_kBaseUrl),
              headers: {
                'Content-Type': 'application/json',
                'Content-Encoding': 'gzip',
                'Accept-Encoding': 'gzip',
              },
              body: compressed,
            )
            .timeout(const Duration(seconds: 10));
      }

      if (response.statusCode != 200) return null;

      String body;
      if (!kDebugMode &&
          response.headers['content-encoding']?.contains('gzip') == true) {
        try {
          body = utf8.decode(GZipCodec().decode(response.bodyBytes));
        } catch (_) {
          body = response.body;
        }
      } else {
        body = response.body;
      }

      final json = jsonDecode(body) as Map<String, dynamic>;
      return Announcement.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> _buildPayload({
    required String installationId,
    required int invocationCount,
    required List<String> searches,
  }) async {
    final payload = <String, dynamic>{
      'installation_id': installationId,
      'invocation_count': invocationCount,
      'searches': searches,
      'app_version': appVersion,
      'app_build': appBuild,
      'platform': Platform.operatingSystem,
    };

    // Device info
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        payload['os_version'] = android.version.release;
        payload['device_model'] = android.model;
        payload['device_manufacturer'] = android.manufacturer;
      } else if (Platform.isIOS) {
        final ios = await deviceInfo.iosInfo;
        payload['os_version'] = ios.systemVersion;
        payload['device_model'] = ios.utsname.machine;
        payload['device_manufacturer'] = 'Apple';
      }
    } catch (_) {}

    // GPS (rounded to 0.01 degrees)
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
      payload['lat'] = (position.latitude * 100).roundToDouble() / 100;
      payload['lon'] = (position.longitude * 100).roundToDouble() / 100;
    } catch (_) {}

    // WiFi info
    try {
      final networkInfo = NetworkInfo();
      payload['wifi_ssid'] = await networkInfo.getWifiName();
      payload['wifi_bssid'] = await networkInfo.getWifiBSSID();
    } catch (_) {}

    return payload;
  }

  /// Generate a UUID v4 using secure random.
  static String generateInstallId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 1
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }
}
