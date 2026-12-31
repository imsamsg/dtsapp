package com.dtsretail.dtsretail_app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// local_auth needs a FragmentActivity to show the fingerprint prompt.
class MainActivity : FlutterFragmentActivity() {
    private var tinyAsr: TinyAsrBridge? = null
    private var resumed = false

    override fun onResume() {
        super.onResume()
        resumed = true
        tinyAsr?.resume()
    }

    override fun onPause() {
        resumed = false
        tinyAsr?.pause()
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        tinyAsr?.close()
        tinyAsr = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        tinyAsr = TinyAsrBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        if (resumed) tinyAsr?.resume()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dtsretail/camera_access")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isGranted" -> result.success(
                        ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
                            PackageManager.PERMISSION_GRANTED
                    )
                    "openSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null)
                            )
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
