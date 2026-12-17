package app.taraz.taraz

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel

object SmsFlavorBridge {
    const val FLAVOR = "direct"
    const val isDirectSmsSupported = true
    private const val SMS_PERM_REQ = 4410
    private var pendingResult: MethodChannel.Result? = null

    fun getSmsPermissionState(context: Context): Map<String, Any> {
        val recv = ContextCompat.checkSelfPermission(context, Manifest.permission.RECEIVE_SMS) ==
            PackageManager.PERMISSION_GRANTED
        val read = ContextCompat.checkSelfPermission(context, Manifest.permission.READ_SMS) ==
            PackageManager.PERMISSION_GRANTED
        val showRationale = context is Activity && (
            ActivityCompat.shouldShowRequestPermissionRationale(context, Manifest.permission.RECEIVE_SMS) ||
                ActivityCompat.shouldShowRequestPermissionRationale(context, Manifest.permission.READ_SMS)
            )
        return mapOf(
            "supported" to true,
            "granted" to (recv && read),
            "receiveGranted" to recv,
            "readGranted" to read,
            "shouldShowRationale" to showRationale
        )
    }

    fun requestSmsPermissions(activity: Activity, result: MethodChannel.Result) {
        val state = getSmsPermissionState(activity)
        if (state["granted"] == true) {
            result.success(true)
            return
        }
        pendingResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.RECEIVE_SMS, Manifest.permission.READ_SMS),
            SMS_PERM_REQ
        )
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != SMS_PERM_REQ) return false
        val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pendingResult?.success(granted)
        pendingResult = null
        return true
    }

    fun scanInboxSms(context: Context, daysBack: Int): List<Map<String, Any>> {
        val readOk = ContextCompat.checkSelfPermission(context, Manifest.permission.READ_SMS) ==
            PackageManager.PERMISSION_GRANTED
        if (!readOk) return emptyList()

        val cutoffMs = System.currentTimeMillis() - (daysBack.coerceIn(1, 365).toLong() * 86_400_000L)
        val out = mutableListOf<Map<String, Any>>()
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE
        )
        context.contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            projection,
            "${Telephony.Sms.DATE} >= ?",
            arrayOf(cutoffMs.toString()),
            "${Telephony.Sms.DATE} ASC"
        )?.use { cursor ->
            val idxAddr = cursor.getColumnIndex(Telephony.Sms.ADDRESS)
            val idxBody = cursor.getColumnIndex(Telephony.Sms.BODY)
            val idxDate = cursor.getColumnIndex(Telephony.Sms.DATE)
            while (cursor.moveToNext()) {
                val sender = if (idxAddr >= 0) cursor.getString(idxAddr).orEmpty() else ""
                val body = if (idxBody >= 0) cursor.getString(idxBody).orEmpty() else ""
                val dateMs = if (idxDate >= 0) cursor.getLong(idxDate) else 0L
                if (!BankSmsQuickFilter.looksLikeBankTransaction(body)) continue
                out.add(
                    mapOf(
                        "sender" to sender,
                        "rawText" to body,
                        "channel" to "sms_direct",
                        "receivedAtMs" to dateMs
                    )
                )
            }
        }
        return out
    }
}
