package app.taraz.taraz

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

class DirectSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        // Group multi-part UTF-16 SMS PDUs by sender
        val grouped = linkedMapOf<String, StringBuilder>()
        var latestTs = System.currentTimeMillis()
        for (sms in messages) {
            val sender = sms.displayOriginatingAddress ?: sms.originatingAddress ?: ""
            val body = sms.displayMessageBody ?: sms.messageBody ?: ""
            if (sms.timestampMillis > 0) latestTs = sms.timestampMillis
            grouped.getOrPut(sender) { StringBuilder() }.append(body)
        }

        val queue = BackgroundSmsQueue(context.applicationContext)
        var anyInserted = false
        for ((sender, sb) in grouped) {
            val fullBody = sb.toString().trim()
            if (!BankSmsQuickFilter.looksLikeBankTransaction(fullBody)) continue
            if (queue.enqueue(sender = sender, body = fullBody, channel = "sms_direct", receivedAtMs = latestTs)) {
                anyInserted = true
                BackgroundSmsQueue.showNotification(
                    context.applicationContext,
                    (latestTs % 100000).toInt(),
                    "تراکنش جدید بانکی ثبت شد",
                    fullBody.lineSequence().take(2).joinToString(" · ")
                )
            }
        }
        if (anyInserted) {
            BackgroundSmsQueue.notifyHostIfAlive()
        }
    }
}
