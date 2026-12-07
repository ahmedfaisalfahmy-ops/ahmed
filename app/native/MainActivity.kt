package com.ahmedfaisal.khazna

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Reads bank / wallet SMS for the Dart side over the "khazna/sms" channel. */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private val reqCode = 4417

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "khazna/sms").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> result.success(granted())
                "requestPermission" -> {
                    if (granted()) {
                        result.success(true)
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        pending?.success(false)
                        pending = result
                        requestPermissions(arrayOf(Manifest.permission.READ_SMS), reqCode)
                    } else {
                        result.success(false)
                    }
                }
                "inbox" -> {
                    if (!granted()) {
                        result.error("denied", "READ_SMS not granted", null)
                    } else {
                        try {
                            val since = (call.argument<Number>("since"))?.toLong()
                                ?: (System.currentTimeMillis() - 60L * 24 * 3600 * 1000)
                            result.success(readInbox(since))
                        } catch (e: Exception) {
                            result.error("failed", e.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun granted(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqCode) {
            pending?.success(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
            pending = null
        }
    }

    private fun readInbox(since: Long): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("address", "body", "date"),
            "date > ?",
            arrayOf(since.toString()),
            "date DESC"
        )?.use { c ->
            val ia = c.getColumnIndex("address")
            val ib = c.getColumnIndex("body")
            val id = c.getColumnIndex("date")
            while (c.moveToNext() && out.size < 2000) {
                out.add(
                    mapOf(
                        "address" to (c.getString(ia) ?: ""),
                        "body" to (c.getString(ib) ?: ""),
                        "date" to c.getLong(id)
                    )
                )
            }
        }
        return out
    }
}
