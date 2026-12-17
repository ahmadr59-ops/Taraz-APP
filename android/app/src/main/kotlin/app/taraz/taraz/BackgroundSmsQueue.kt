package app.taraz.taraz

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

class BackgroundSmsQueue(context: Context) :
    SQLiteOpenHelper(context.applicationContext, "taraz_bg_sms.db", null, 1) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS pending_sms (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                dedup_key TEXT UNIQUE NOT NULL,
                sender TEXT NOT NULL,
                body TEXT NOT NULL,
                channel TEXT NOT NULL,
                received_at INTEGER NOT NULL
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit

    fun enqueue(
        sender: String,
        body: String,
        channel: String,
        receivedAtMs: Long = System.currentTimeMillis()
    ): Boolean {
        val dedup = BankSmsQuickFilter.dedupKey(body, receivedAtMs)
        val cv = ContentValues().apply {
            put("dedup_key", dedup)
            put("sender", sender)
            put("body", body)
            put("channel", channel)
            put("received_at", receivedAtMs)
        }
        val rowId = writableDatabase.insertWithOnConflict(
            "pending_sms",
            null,
            cv,
            SQLiteDatabase.CONFLICT_IGNORE
        )
        return rowId != -1L
    }

    fun drainAll(): List<Map<String, Any>> {
        val out = mutableListOf<Map<String, Any>>()
        readableDatabase.rawQuery(
            "SELECT id, sender, body, channel, received_at FROM pending_sms ORDER BY received_at ASC",
            null
        ).use { cursor ->
            while (cursor.moveToNext()) {
                out.add(
                    mapOf(
                        "nativeId" to cursor.getLong(0).toString(),
                        "sender" to cursor.getString(1),
                        "rawText" to cursor.getString(2),
                        "channel" to cursor.getString(3),
                        "receivedAtMs" to cursor.getLong(4)
                    )
                )
            }
        }
        return out
    }

    fun deleteByIds(ids: List<String>) {
        if (ids.isEmpty()) return
        val placeholders = ids.joinToString(",") { "?" }
        writableDatabase.delete("pending_sms", "id IN ($placeholders)", ids.toTypedArray())
    }

    companion object {
        const val CHANNEL_ID = "taraz_sms_channel"
        @Volatile
        var onNewMessageListener: (() -> Unit)? = null

        fun notifyHostIfAlive() {
            onNewMessageListener?.invoke()
        }

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (mgr.getNotificationChannel(CHANNEL_ID) == null) {
                    val ch = NotificationChannel(
                        CHANNEL_ID,
                        "تراکنش‌های بانکی تراز",
                        NotificationManager.IMPORTANCE_DEFAULT
                    ).apply {
                        description = "اعلان دریافت خودکار پیامک‌های بانکی و یادآور اقساط"
                    }
                    mgr.createNotificationChannel(ch)
                }
            }
        }

        fun showNotification(context: Context, id: Int, title: String, body: String) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val granted = ContextCompat.checkSelfPermission(
                    context,
                    android.Manifest.permission.POST_NOTIFICATIONS
                ) == PackageManager.PERMISSION_GRANTED
                if (!granted) return
            }
            ensureChannel(context)
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setContentIntent(pending)
                .build()
            NotificationManagerCompat.from(context).notify(id, notification)
        }
    }
}
