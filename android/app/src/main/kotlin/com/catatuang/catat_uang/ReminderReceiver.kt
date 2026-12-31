package com.catatuang.catat_uang

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import java.util.Calendar

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "CatatUang"
        val body = intent.getStringExtra(EXTRA_BODY) ?: "Sudah catat transaksi hari ini?"
        val notifId = intent.getIntExtra(EXTRA_NOTIF_ID, DAILY_REQ_CODE)
        val isDaily = intent.getBooleanExtra(EXTRA_IS_DAILY, false)

        ReminderScheduler.showNotification(context, notifId, title, body)

        if (isDaily) {
            val hour = intent.getIntExtra(EXTRA_HOUR, 20)
            val minute = intent.getIntExtra(EXTRA_MINUTE, 0)
            ReminderScheduler.scheduleDaily(
                context = context,
                enabled = true,
                hour = hour,
                minute = minute,
                title = title,
                body = body,
                forceTomorrow = true
            )
        }
    }

    companion object {
        const val CHANNEL_ID = "catatuang_reminders"
        const val DAILY_REQ_CODE = 9100
        const val ONESHOT_BASE_CODE = 9200
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_NOTIF_ID = "notif_id"
        const val EXTRA_IS_DAILY = "is_daily"
        const val EXTRA_HOUR = "hour"
        const val EXTRA_MINUTE = "minute"
    }
}

object ReminderScheduler {
    private const val PREFS_NAME = "catatuang_reminder_prefs"
    private const val KEY_ONESHOT_COUNT = "oneshot_count"

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = mgr.getNotificationChannel(ReminderReceiver.CHANNEL_ID)
            if (existing == null) {
                val ch = NotificationChannel(
                    ReminderReceiver.CHANNEL_ID,
                    "Pengingat CatatUang",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Pengingat catat transaksi harian dan jatuh tempo tagihan/hutang"
                }
                mgr.createNotificationChannel(ch)
            }
        }
    }

    fun showNotification(context: Context, notifId: Int, title: String, body: String) {
        ensureChannel(context)
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val contentIntent = PendingIntent.getActivity(context, notifId, openIntent, piFlags)

        val smallIcon = if (context.applicationInfo.icon != 0) {
            context.applicationInfo.icon
        } else {
            android.R.drawable.ic_dialog_info
        }

        val notif = NotificationCompat.Builder(context, ReminderReceiver.CHANNEL_ID)
            .setSmallIcon(smallIcon)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .build()

        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            mgr.notify(notifId, notif)
        } catch (_: SecurityException) {
            // Ignored if POST_NOTIFICATIONS is not granted
        }
    }

    fun scheduleDaily(
        context: Context,
        enabled: Boolean,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
        forceTomorrow: Boolean = false
    ) {
        val alarmMgr = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra(ReminderReceiver.EXTRA_TITLE, title)
            putExtra(ReminderReceiver.EXTRA_BODY, body)
            putExtra(ReminderReceiver.EXTRA_NOTIF_ID, ReminderReceiver.DAILY_REQ_CODE)
            putExtra(ReminderReceiver.EXTRA_IS_DAILY, true)
            putExtra(ReminderReceiver.EXTRA_HOUR, hour)
            putExtra(ReminderReceiver.EXTRA_MINUTE, minute)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pi = PendingIntent.getBroadcast(
            context,
            ReminderReceiver.DAILY_REQ_CODE,
            intent,
            piFlags
        )

        alarmMgr.cancel(pi)
        if (!enabled) return

        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour.coerceIn(0, 23))
            set(Calendar.MINUTE, minute.coerceIn(0, 59))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (forceTomorrow || timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }

        scheduleAt(alarmMgr, cal.timeInMillis, pi)
    }

    fun scheduleOneShots(context: Context, items: List<Map<String, Any?>>) {
        cancelOneShots(context)
        val alarmMgr = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val nowMs = System.currentTimeMillis()
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

        var scheduled = 0
        for (item in items.take(40)) {
            val triggerMs = (item["triggerEpochMs"] as? Number)?.toLong() ?: continue
            if (triggerMs <= nowMs) continue
            val title = (item["title"] as? String)?.ifBlank { "CatatUang" } ?: "CatatUang"
            val body = (item["body"] as? String) ?: ""
            val reqCode = ReminderReceiver.ONESHOT_BASE_CODE + scheduled

            val intent = Intent(context, ReminderReceiver::class.java).apply {
                putExtra(ReminderReceiver.EXTRA_TITLE, title)
                putExtra(ReminderReceiver.EXTRA_BODY, body)
                putExtra(ReminderReceiver.EXTRA_NOTIF_ID, reqCode)
                putExtra(ReminderReceiver.EXTRA_IS_DAILY, false)
            }
            val pi = PendingIntent.getBroadcast(context, reqCode, intent, piFlags)
            scheduleAt(alarmMgr, triggerMs, pi)
            scheduled += 1
        }

        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putInt(KEY_ONESHOT_COUNT, scheduled)
            .apply()
    }

    private fun cancelOneShots(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val prevCount = prefs.getInt(KEY_ONESHOT_COUNT, 0)
        if (prevCount <= 0) return

        val alarmMgr = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val piFlags = PendingIntent.FLAG_NO_CREATE or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        for (i in 0 until prevCount) {
            val reqCode = ReminderReceiver.ONESHOT_BASE_CODE + i
            val intent = Intent(context, ReminderReceiver::class.java)
            val pi = PendingIntent.getBroadcast(context, reqCode, intent, piFlags)
            if (pi != null) {
                alarmMgr.cancel(pi)
                pi.cancel()
            }
        }
        prefs.edit().putInt(KEY_ONESHOT_COUNT, 0).apply()
    }

    fun cancelAll(context: Context) {
        scheduleDaily(context, enabled = false, hour = 20, minute = 0, title = "", body = "")
        cancelOneShots(context)
    }

    private fun scheduleAt(alarmMgr: AlarmManager, triggerAtMs: Long, pi: PendingIntent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            alarmMgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
        } else {
            alarmMgr.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
        }
    }
}
