package dev.rootx.rootx_app

import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Read-only ROOTX bridge for Android.
 * It reports Build properties and whether known manager packages are visible.
 * An installed manager app is NOT proof that the device currently has root.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "dev.rootx/device"
    private val managerPackages = linkedMapOf(
        "Magisk" to "com.topjohnwu.magisk",
        "KernelSU" to "me.weishu.kernelsu",
        "APatch" to "me.bmax.apatch"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanDevices" -> result.success(scanDevice())
                    "detectRootManagers" -> result.success(detectManagers())
                    "readTelemetry" -> result.success(mapOf(
                        "supported" to false,
                        "reason" to "not-implemented",
                        "source" to "live"
                    ))
                    "readBootloaderState" -> result.success(mapOf(
                        "supported" to false,
                        "reason" to "requires-oem-managed-probe",
                        "status" to "unknown",
                        "source" to "live"
                    ))
                    else -> result.notImplemented()
                }
            }
    }

    private fun scanDevice(): Map<String, Any> {
        val kernel = try {
            File("/proc/version").bufferedReader().use { it.readLine() ?: "Unavailable" }
        } catch (_: Exception) {
            "Unavailable"
        }
        return mapOf(
            "supported" to true,
            "source" to "live",
            "devices" to listOf(
                mapOf(
                    "id" to Build.FINGERPRINT,
                    "manufacturer" to Build.MANUFACTURER.orEmpty(),
                    "model" to Build.MODEL.orEmpty(),
                    "androidVersion" to "Android ${Build.VERSION.RELEASE}",
                    "kernel" to kernel,
                    "source" to "live"
                )
            )
        )
    }

    private fun detectManagers(): Map<String, Any> {
        val managers = managerPackages.map { (name, packageName) ->
            mapOf(
                "name" to name,
                "status" to packageVisibility(packageName),
                "version" to null
            )
        }
        return mapOf("supported" to true, "source" to "live", "managers" to managers)
    }

    @Suppress("DEPRECATION")
    private fun packageVisibility(packageName: String): String {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                packageManager.getPackageInfo(packageName, 0)
            }
            "installed"
        } catch (_: PackageManager.NameNotFoundException) {
            "not_detected"
        } catch (_: SecurityException) {
            "unknown"
        }
    }
}
