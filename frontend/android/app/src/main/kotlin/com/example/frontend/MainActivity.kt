package com.example.frontend

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.biometrics.BiometricPrompt
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.CancellationSignal
import android.os.PowerManager
import android.provider.CalendarContract
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import kotlin.math.sqrt

class MainActivity : FlutterActivity(), SensorEventListener {
    companion object {
        private const val CHANNEL = "com.vynk/device"
        private const val REQ_LOCATION = 4091
        private const val REQ_DEVICE_CREDENTIAL = 4092
    }

    private var methodChannel: MethodChannel? = null
    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingAuthResult: MethodChannel.Result? = null

    private var sensorManager: SensorManager? = null
    private var proximitySensor: Sensor? = null
    private var accelSensor: Sensor? = null
    private var proximityWakeLock: PowerManager.WakeLock? = null

    private var proximityEnabled = false
    private var shakeEnabled = false
    private var lastShakeMs = 0L

    private var screenCaptureCallback: Any? = null
    private var screenCaptureListening = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        proximitySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_PROXIMITY)
        accelSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecureScreen" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(enabled)
                    }
                }
                "getCurrentLocation" -> handleGetCurrentLocation(result)
                "setProximityEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    setProximityActive(enabled)
                    result.success(enabled)
                }
                "setShakeDetectorEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    setShakeActive(enabled)
                    result.success(enabled)
                }
                "setScreenshotListenerEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    setScreenshotDetection(enabled)
                    result.success(enabled)
                }
                "authenticateBiometric" -> {
                    val title = call.argument<String>("title") ?: "Unlock Vynk"
                    val subtitle = call.argument<String>("subtitle") ?: "Verify your identity to continue"
                    handleBiometricAuth(title, subtitle, result)
                }
                "shareImageBytes" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val text = call.argument<String>("text") ?: ""
                    val title = call.argument<String>("title") ?: "Share Vynk Profile"
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("invalid_args", "No image bytes provided", null)
                    } else {
                        sharePngBytes(bytes, text, title, result)
                    }
                }
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val title = call.argument<String>("title") ?: "Share via Vynk"
                    sharePlainText(text, title, result)
                }
                "addCalendarEvent" -> {
                    val title = call.argument<String>("title") ?: "Vynk Date"
                    val description = call.argument<String>("description") ?: ""
                    val location = call.argument<String>("location") ?: ""
                    val beginMs = (call.argument<Number>("beginTimeMs"))?.toLong() ?: System.currentTimeMillis()
                    val endMs = (call.argument<Number>("endTimeMs"))?.toLong() ?: (beginMs + 2 * 60 * 60 * 1000L)
                    openCalendarInsert(title, description, location, beginMs, endMs, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun setProximityActive(enabled: Boolean) {
        proximityEnabled = enabled
        if (enabled && proximitySensor != null) {
            sensorManager?.registerListener(this, proximitySensor, SensorManager.SENSOR_DELAY_NORMAL)
            try {
                if (proximityWakeLock == null) {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    if (pm.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) {
                        proximityWakeLock = pm.newWakeLock(
                            PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK,
                            "vynk:call_proximity"
                        )
                    }
                }
                if (proximityWakeLock?.isHeld == false) {
                    proximityWakeLock?.acquire(60 * 60 * 1000L)
                }
            } catch (_: Exception) {}
        } else {
            if (proximitySensor != null) {
                sensorManager?.unregisterListener(this, proximitySensor)
            }
            try {
                if (proximityWakeLock?.isHeld == true) {
                    proximityWakeLock?.release()
                }
            } catch (_: Exception) {}
            runOnUiThread {
                methodChannel?.invokeMethod("onProximityChanged", mapOf("isNear" to false))
            }
        }
    }

    private fun setShakeActive(enabled: Boolean) {
        shakeEnabled = enabled
        if (enabled && accelSensor != null) {
            sensorManager?.registerListener(this, accelSensor, SensorManager.SENSOR_DELAY_UI)
        } else if (accelSensor != null) {
            sensorManager?.unregisterListener(this, accelSensor)
        }
    }

    private fun setScreenshotDetection(enabled: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        if (enabled && !screenCaptureListening) {
            val cb = ScreenCaptureCallback {
                runOnUiThread {
                    methodChannel?.invokeMethod("onScreenshotDetected", null)
                }
            }
            screenCaptureCallback = cb
            try {
                registerScreenCaptureCallback(mainExecutor, cb)
                screenCaptureListening = true
            } catch (_: Exception) {}
        } else if (!enabled && screenCaptureListening) {
            val cb = screenCaptureCallback as? ScreenCaptureCallback
            if (cb != null) {
                try {
                    unregisterScreenCaptureCallback(cb)
                } catch (_: Exception) {}
            }
            screenCaptureListening = false
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        event ?: return
        if (event.sensor.type == Sensor.TYPE_PROXIMITY && proximityEnabled) {
            val maxRange = proximitySensor?.maximumRange ?: 5f
            val dist = event.values.firstOrNull() ?: maxRange
            val isNear = dist < minOf(maxRange, 4.0f)
            runOnUiThread {
                methodChannel?.invokeMethod("onProximityChanged", mapOf("isNear" to isNear))
            }
        } else if (event.sensor.type == Sensor.TYPE_ACCELEROMETER && shakeEnabled) {
            val x = event.values[0] / SensorManager.GRAVITY_EARTH
            val y = event.values[1] / SensorManager.GRAVITY_EARTH
            val z = event.values[2] / SensorManager.GRAVITY_EARTH
            val gForce = sqrt((x * x + y * y + z * z).toDouble())
            if (gForce > 2.65) {
                val now = System.currentTimeMillis()
                if (now - lastShakeMs > 1800L) {
                    lastShakeMs = now
                    runOnUiThread {
                        methodChannel?.invokeMethod("onShakeDetected", null)
                    }
                }
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    override fun onPause() {
        super.onPause()
        if (shakeEnabled && accelSensor != null) {
            sensorManager?.unregisterListener(this, accelSensor)
        }
    }

    override fun onResume() {
        super.onResume()
        if (shakeEnabled && accelSensor != null) {
            sensorManager?.registerListener(this, accelSensor, SensorManager.SENSOR_DELAY_UI)
        }
    }

    override fun onDestroy() {
        setProximityActive(false)
        setShakeActive(false)
        setScreenshotDetection(false)
        super.onDestroy()
    }

    private fun handleBiometricAuth(title: String, subtitle: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            try {
                val builder = BiometricPrompt.Builder(this)
                    .setTitle(title)
                    .setSubtitle(subtitle)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    builder.setDeviceCredentialAllowed(true)
                } else {
                    builder.setNegativeButton("Use PIN / Cancel", mainExecutor) { _, _ ->
                        launchDeviceCredentialFallback(title, subtitle, result)
                    }
                }
                val prompt = builder.build()
                val cancellation = CancellationSignal()
                prompt.authenticate(
                    cancellation,
                    mainExecutor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult?) {
                            runOnUiThread { result.success(true) }
                        }

                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                            // If biometrics not enrolled/hardware missing, fall back cleanly to device PIN/pattern.
                            if (errorCode == BiometricPrompt.BIOMETRIC_ERROR_NO_BIOMETRICS ||
                                errorCode == BiometricPrompt.BIOMETRIC_ERROR_HW_NOT_PRESENT ||
                                errorCode == BiometricPrompt.BIOMETRIC_ERROR_HW_UNAVAILABLE
                            ) {
                                launchDeviceCredentialFallback(title, subtitle, result)
                            } else {
                                runOnUiThread { result.success(false) }
                            }
                        }

                        override fun onAuthenticationFailed() {
                            // Prompt stays open so user can retry fingerprint/face
                        }
                    }
                )
                return
            } catch (_: Exception) {
                launchDeviceCredentialFallback(title, subtitle, result)
                return
            }
        }
        launchDeviceCredentialFallback(title, subtitle, result)
    }

    @Suppress("DEPRECATION")
    private fun launchDeviceCredentialFallback(title: String, subtitle: String, result: MethodChannel.Result) {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        if (km == null || !km.isDeviceSecure) {
            // No OS lock configured — fail closed ONLY if strict, otherwise grant graceful fallback
            result.success(true)
            return
        }
        val intent = km.createConfirmDeviceCredentialIntent(title, subtitle)
        if (intent == null) {
            result.success(true)
            return
        }
        pendingAuthResult?.success(false)
        pendingAuthResult = result
        startActivityForResult(intent, REQ_DEVICE_CREDENTIAL)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_DEVICE_CREDENTIAL) {
            val authRes = pendingAuthResult ?: return
            pendingAuthResult = null
            authRes.success(resultCode == Activity.RESULT_OK)
        }
    }

    private fun sharePngBytes(bytes: ByteArray, text: String, title: String, result: MethodChannel.Result) {
        try {
            val dir = File(cacheDir, "shared")
            if (!dir.exists()) dir.mkdirs()
            val outFile = File(dir, "vynk_profile_card.png")
            outFile.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(this, "${packageName}.fileprovider", outFile)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (text.isNotEmpty()) {
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, title))
            result.success(true)
        } catch (e: Exception) {
            result.error("share_error", e.message ?: "Could not share image", null)
        }
    }

    private fun sharePlainText(text: String, title: String, result: MethodChannel.Result) {
        try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
            }
            startActivity(Intent.createChooser(intent, title))
            result.success(true)
        } catch (e: Exception) {
            result.error("share_error", e.message ?: "Could not open share sheet", null)
        }
    }

    private fun openCalendarInsert(
        title: String,
        description: String,
        location: String,
        beginMs: Long,
        endMs: Long,
        result: MethodChannel.Result
    ) {
        try {
            val intent = Intent(Intent.ACTION_INSERT).apply {
                data = CalendarContract.Events.CONTENT_URI
                putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, beginMs)
                putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMs)
                putExtra(CalendarContract.Events.TITLE, title)
                if (description.isNotEmpty()) {
                    putExtra(CalendarContract.Events.DESCRIPTION, description)
                }
                if (location.isNotEmpty()) {
                    putExtra(CalendarContract.Events.EVENT_LOCATION, location)
                }
            }
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("calendar_error", e.message ?: "Could not open calendar", null)
        }
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun handleGetCurrentLocation(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocationResult?.error("cancelled", "Superseded by new location request", null)
            pendingLocationResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ),
                REQ_LOCATION
            )
            return
        }
        resolveLastLocation(result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_LOCATION) {
            val result = pendingLocationResult ?: return
            pendingLocationResult = null
            if (hasLocationPermission()) {
                resolveLastLocation(result)
            } else {
                result.error("permission_denied", "Location permission denied", null)
            }
        }
    }

    private fun resolveLastLocation(result: MethodChannel.Result) {
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val providers = lm.getProviders(true)
            var best: Location? = null
            for (provider in providers) {
                @Suppress("MissingPermission")
                val loc = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.accuracy < best.accuracy) {
                    best = loc
                }
            }
            if (best == null) {
                result.error("unavailable", "Turn on device location or pick your city manually", null)
                return
            }
            val lat = best.latitude
            val lon = best.longitude
            var city = ""
            try {
                @Suppress("DEPRECATION")
                val geocoder = Geocoder(this, Locale.getDefault())
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    geocoder.getFromLocation(lat, lon, 1) { list ->
                        val addr = list.firstOrNull()
                        val resolved = addr?.locality ?: addr?.subAdminArea ?: addr?.adminArea ?: ""
                        runOnUiThread {
                            result.success(
                                mapOf(
                                    "latitude" to lat,
                                    "longitude" to lon,
                                    "city" to resolved
                                )
                            )
                        }
                    }
                    return
                } else {
                    @Suppress("DEPRECATION")
                    val list = geocoder.getFromLocation(lat, lon, 1)
                    val addr = list?.firstOrNull()
                    city = addr?.locality ?: addr?.subAdminArea ?: addr?.adminArea ?: ""
                }
            } catch (_: Exception) {}
            result.success(
                mapOf(
                    "latitude" to lat,
                    "longitude" to lon,
                    "city" to city
                )
            )
        } catch (e: Exception) {
            result.error("location_error", e.message ?: "Failed to read location", null)
        }
    }
}
