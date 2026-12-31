package com.catatuang.catat_uang

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

class BankNotificationListenerService : NotificationListenerService() {
    companion object {
        const val PREFS_NAME = "catatuang_notif_prefs"
        const val KEY_QUEUE = "captured_queue_json"
        const val KEY_ALLOWED_PACKAGES = "allowed_packages"
        private const val MAX_QUEUE_SIZE = 50

        val DEFAULT_ALLOWED_PACKAGES: Set<String> = setOf(
            "com.bca",
            "com.bca.mybca.omni.android",
            "com.bcadigital.blu",
            "id.bmri.livin",
            "com.bankmandiri.mandirionline",
            "id.co.bri.brimo",
            "id.bni.wondr",
            "src.com.bni",
            "com.bsm.activity2",
            "id.co.bankbsi.superapp",
            "id.co.bankbkemobile.digitalbank",
            "com.jago.digitalBanking",
            "id.co.cimbniaga.mobile.android",
            "com.gojek.gopay",
            "com.gojek.app",
            "ovo.id",
            "id.dana",
            "com.shopee.id",
            "com.shopeepay.id",
            "com.telkom.mwallet"
        )

        @Volatile
        var onNewCapturedListener: (() -> Unit)? = null

        fun getAllowedPackages(context: Context): Set<String> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getStringSet(KEY_ALLOWED_PACKAGES, null) ?: DEFAULT_ALLOWED_PACKAGES
        }

        fun setAllowedPackages(context: Context, packages: Set<String>) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putStringSet(KEY_ALLOWED_PACKAGES, packages).apply()
        }

        @Synchronized
        fun enqueueNotif(
            context: Context,
            packageName: String,
            title: String,
            text: String,
            timestampMs: Long
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
            val arr = try {
                JSONArray(raw)
            } catch (_: Exception) {
                JSONArray()
            }

            val obj = JSONObject().apply {
                put("packageName", packageName)
                put("title", title.take(160))
                put("text", text.take(600))
                put("timestampMs", timestampMs)
            }
            arr.put(obj)

            val trimmed = JSONArray()
            val start = (arr.length() - MAX_QUEUE_SIZE).coerceAtLeast(0)
            for (i in start until arr.length()) {
                trimmed.put(arr.get(i))
            }
            prefs.edit().putString(KEY_QUEUE, trimmed.toString()).apply()
            onNewCapturedListener?.invoke()
        }

        @Synchronized
        fun readQueueJson(context: Context): String {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getString(KEY_QUEUE, "[]") ?: "[]"
        }

        @Synchronized
        fun clearQueue(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(KEY_QUEUE, "[]").apply()
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (pkg == applicationContext.packageName) return
        if (sbn.isOngoing) return

        val allowed = getAllowedPackages(applicationContext)
        if (!allowed.contains(pkg)) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
        val normalText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
        val body = if (!bigText.isNullOrEmpty()) bigText else (normalText ?: "")

        if (title.isEmpty() && body.isEmpty()) return

        enqueueNotif(
            context = applicationContext,
            packageName = pkg,
            title = title,
            text = body,
            timestampMs = sbn.postTime.takeIf { it > 0 } ?: System.currentTimeMillis()
        )
    }
}
