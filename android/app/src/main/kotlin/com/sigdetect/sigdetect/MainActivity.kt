package com.sigdetect.sigdetect

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.RingtoneManager
import android.net.wifi.WifiManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var wifiReceiver: BroadcastReceiver? = null
    private var wifiEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.sigdetect/audio")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playSystemNotification" -> {
                        try {
                            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                            val ringtone = RingtoneManager.getRingtone(applicationContext, uri)
                            ringtone?.play()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("PLAY_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.sigdetect/wifi_rssi")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    wifiEventSink = events
                    registerWifiReceiver()
                    emitConnectedWifiInfo()
                }

                override fun onCancel(arguments: Any?) {
                    unregisterWifiReceiver()
                    wifiEventSink = null
                }
            })
    }

    private fun registerWifiReceiver() {
        if (wifiReceiver != null) return

        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                emitConnectedWifiInfo()
            }
        }

        val filter = IntentFilter().apply {
            addAction(WifiManager.RSSI_CHANGED_ACTION)
            addAction(WifiManager.NETWORK_STATE_CHANGED_ACTION)
            addAction(WifiManager.WIFI_STATE_CHANGED_ACTION)
        }

        registerReceiver(receiver, filter)
        wifiReceiver = receiver
    }

    private fun unregisterWifiReceiver() {
        val receiver = wifiReceiver ?: return
        unregisterReceiver(receiver)
        wifiReceiver = null
    }

    private fun emitConnectedWifiInfo() {
        val sink = wifiEventSink ?: return
        val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        if (wifiManager == null || !wifiManager.isWifiEnabled) {
            sink.success(mapOf("connected" to false, "wifiEnabled" to false))
            return
        }

        val info = wifiManager.connectionInfo
        val bssid = info?.bssid
        if (info == null || info.networkId == -1 || bssid.isNullOrBlank() || bssid == "02:00:00:00:00:00") {
            sink.success(mapOf("connected" to false, "wifiEnabled" to true))
            return
        }

        val rawSsid = info.ssid ?: ""
        val ssid = rawSsid.removePrefix("\"").removeSuffix("\"")
        if (ssid.isBlank() || ssid == "<unknown ssid>") {
            sink.success(mapOf("connected" to false, "wifiEnabled" to true))
            return
        }

        sink.success(
            mapOf(
                "connected" to true,
                "wifiEnabled" to true,
                "ssid" to ssid,
                "bssid" to bssid,
                "rssi" to info.rssi,
                "frequency" to info.frequency,
            ),
        )
    }

    override fun onDestroy() {
        unregisterWifiReceiver()
        super.onDestroy()
    }
}
