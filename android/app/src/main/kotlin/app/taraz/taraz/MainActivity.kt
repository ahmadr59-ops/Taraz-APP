package app.taraz.taraz

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "app.taraz.taraz/native"
    private var methodChannel: MethodChannel? = null
    private var pendingSharedText: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractSharedText(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractSharedText(intent)?.let { text ->
            methodChannel?.invokeMethod("onSharedText", text)
        }
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent?.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val shared = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            if (!shared.isNullOrEmpty()) {
                pendingSharedText = shared
                return shared
            }
        }
        return null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel = channel

        BackgroundSmsQueue.onNewMessageListener = {
            runOnUiThread {
                channel.invokeMethod("onNewBackgroundSms", null)
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getFlavorInfo" -> {
                    result.success(
                        mapOf(
                            "flavor" to SmsFlavorBridge.FLAVOR,
                            "directSmsSupported" to SmsFlavorBridge.isDirectSmsSupported,
                            "sdkInt" to Build.VERSION.SDK_INT
                        )
                    )
                }

                "consumeSharedText" -> {
                    val txt = pendingSharedText
                    pendingSharedText = null
                    result.success(txt)
                }

                "drainBackgroundSms" -> {
                    val rows = BackgroundSmsQueue(applicationContext).drainAll()
                    result.success(rows)
                }

                "ackBackgroundSms" -> {
                    val ids = call.argument<List<String>>("ids") ?: emptyList()
                    BackgroundSmsQueue(applicationContext).deleteByIds(ids)
                    result.success(true)
                }

                "getSmsPermissionState" -> {
                    result.success(SmsFlavorBridge.getSmsPermissionState(this))
                }

                "requestSmsPermissions" -> {
                    SmsFlavorBridge.requestSmsPermissions(this, result)
                }

                "scanInboxSms" -> {
                    val daysBack = call.argument<Int>("daysBack") ?: 30
                    Thread {
                        val list = SmsFlavorBridge.scanInboxSms(applicationContext, daysBack)
                        runOnUiThread { result.success(list) }
                    }.start()
                }

                "isNotificationAccessEnabled" -> {
                    result.success(isNotificationServiceEnabled())
                }

                "openNotificationAccessSettings" -> {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }

                "openAppSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null)
                    ).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }

                "setSecureScreen" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(true)
                }

                "postLocalNotification" -> {
                    val title = call.argument<String>("title") ?: "تراز"
                    val body = call.argument<String>("body") ?: ""
                    val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 100000).toInt()
                    BackgroundSmsQueue.showNotification(applicationContext, id, title, body)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (SmsFlavorBridge.onRequestPermissionsResult(requestCode, grantResults)) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun isNotificationServiceEnabled(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        val expected = ComponentName(this, BankNotificationListenerService::class.java).flattenToString()
        return enabled.split(':').any { it.equals(expected, ignoreCase = true) }
    }

    override fun onDestroy() {
        BackgroundSmsQueue.onNewMessageListener = null
        super.onDestroy()
    }
}
