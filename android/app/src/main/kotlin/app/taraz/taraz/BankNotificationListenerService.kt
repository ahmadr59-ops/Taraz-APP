package app.taraz.taraz

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class BankNotificationListenerService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        if (sbn.packageName == packageName) return
        val extras = sbn.notification?.extras ?: return

        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        val shortText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
        val body = (bigText ?: shortText).orEmpty().trim()
        if (body.isEmpty()) return

        val combined = if (title.isNotBlank() && !body.contains(title)) "$title\n$body" else body
        if (!BankSmsQuickFilter.looksLikeBankTransaction(combined)) return

        val inserted = BackgroundSmsQueue(applicationContext).enqueue(
            sender = title.ifBlank { sbn.packageName },
            body = combined,
            channel = "notification",
            receivedAtMs = sbn.postTime
        )
        if (inserted) {
            BackgroundSmsQueue.notifyHostIfAlive()
        }
    }
}
