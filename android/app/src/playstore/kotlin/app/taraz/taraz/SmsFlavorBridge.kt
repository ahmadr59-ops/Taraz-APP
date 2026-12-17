package app.taraz.taraz

import android.app.Activity
import android.content.Context
import io.flutter.plugin.common.MethodChannel

object SmsFlavorBridge {
    const val FLAVOR = "playstore"
    const val isDirectSmsSupported = false

    fun getSmsPermissionState(context: Context): Map<String, Any> = mapOf(
        "supported" to false,
        "granted" to false,
        "receiveGranted" to false,
        "readGranted" to false,
        "shouldShowRationale" to false
    )

    fun requestSmsPermissions(activity: Activity, result: MethodChannel.Result) {
        result.success(false)
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean = false

    fun scanInboxSms(context: Context, daysBack: Int): List<Map<String, Any>> = emptyList()
}
