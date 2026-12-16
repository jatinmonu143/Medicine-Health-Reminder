package app.medicinehealth.medicine_health_reminder

import android.Manifest
import android.content.pm.PackageManager
import android.content.Intent
import android.net.Uri
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity(), SensorEventListener {
    private val methodChannelName = "app.medicinehealth/step_counter"
    private val eventChannelName = "app.medicinehealth/step_counter_events"
    private val permissionRequestCode = 4817
    private var eventSink: EventChannel.EventSink? = null
    private var permissionResult: MethodChannel.Result? = null
    private var stepSensor: Sensor? = null
    private var sensorManager: SensorManager? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(SENSOR_SERVICE) as SensorManager
        stepSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler(::handleMethodCall)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    stopStepSensor()
                }
            })
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(
                mapOf(
                    "supported" to (stepSensor != null),
                    "permissionGranted" to hasActivityPermission(),
                    "permissionPermanentlyDenied" to permissionPermanentlyDenied(),
                ),
            )
            "requestPermission" -> requestActivityPermission(result)
            "openSettings" -> {
                startActivity(
                    Intent(
                        android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName"),
                    ),
                )
                result.success(null)
            }
            "start" -> {
                if (stepSensor == null) {
                    result.success(false)
                } else if (!hasActivityPermission()) {
                    result.success(false)
                } else {
                    val started = sensorManager?.registerListener(
                        this,
                        stepSensor,
                        SensorManager.SENSOR_DELAY_NORMAL,
                    ) ?: false
                    result.success(started)
                }
            }
            "stop" -> {
                stopStepSensor()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun hasActivityPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACTIVITY_RECOGNITION,
            ) == PackageManager.PERMISSION_GRANTED

    private fun requestActivityPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || hasActivityPermission()) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("permission_in_progress", "Permission request is already running", null)
            return
        }
        if (permissionPermanentlyDenied()) {
            result.success(false)
            return
        }
        permissionResult = result
        getSharedPreferences("step_counter", MODE_PRIVATE)
            .edit()
            .putBoolean("permission_asked", true)
            .apply()
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.ACTIVITY_RECOGNITION),
            permissionRequestCode,
        )
    }

    private fun permissionPermanentlyDenied(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !hasActivityPermission() &&
            getSharedPreferences("step_counter", MODE_PRIVATE)
                .getBoolean("permission_asked", false) &&
            !ActivityCompat.shouldShowRequestPermissionRationale(
                this,
                Manifest.permission.ACTIVITY_RECOGNITION,
            )

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) return
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        permissionResult?.success(granted)
        permissionResult = null
    }

    override fun onSensorChanged(event: SensorEvent?) {
        val totalSteps = event?.values?.firstOrNull() ?: return
        eventSink?.success(totalSteps.toDouble())
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    private fun stopStepSensor() {
        sensorManager?.unregisterListener(this)
    }

    override fun onDestroy() {
        stopStepSensor()
        super.onDestroy()
    }
}
