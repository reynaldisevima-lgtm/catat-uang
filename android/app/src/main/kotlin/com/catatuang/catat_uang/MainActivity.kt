package com.catatuang.catat_uang

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.provider.Settings
import android.speech.RecognizerIntent
import androidx.browser.customtabs.CustomTabsIntent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "catatuang/native"
        private const val REQ_CAMERA_PERMISSION = 4001
        private const val REQ_CAMERA_CAPTURE = 4002
        private const val REQ_GALLERY_PICK = 4003
        private const val REQ_NOTIF_PERMISSION = 4004
        private const val REQ_VOICE_INPUT = 4005
    }

    private var methodChannel: MethodChannel? = null
    private var pendingReceiptResult: MethodChannel.Result? = null
    private var pendingPhotoUri: Uri? = null
    private var pendingAuthResult: MethodChannel.Result? = null
    private var pendingNotifPermResult: MethodChannel.Result? = null
    private var pendingVoiceResult: MethodChannel.Result? = null
    private var pendingAuthScheme: String = "catatuang"
    private var awaitingBrowserReturn: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingNotifIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = ch
        ch.setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }
        BankNotificationListenerService.onNewCapturedListener = {
            runOnUiThread {
                methodChannel?.invokeMethod("onBankNotifReceived", null)
            }
        }
    }

    override fun onDestroy() {
        BankNotificationListenerService.onNewCapturedListener = null
        super.onDestroy()
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scanReceipt" -> {
                val source = call.argument<String>("source") ?: "camera"
                pendingReceiptResult?.error("CANCELLED", "Pemindaian sebelumnya dibatalkan.", null)
                pendingReceiptResult = result
                if (source == "camera") {
                    startCameraWithPermissionCheck()
                } else {
                    launchGalleryPicker()
                }
            }
            "startWebAuth" -> {
                val url = call.argument<String>("url")
                val scheme = call.argument<String>("callbackScheme") ?: "catatuang"
                if (url.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "URL login tidak valid.", null)
                    return
                }
                pendingAuthResult?.success(null)
                pendingAuthResult = result
                pendingAuthScheme = scheme
                awaitingBrowserReturn = true
                launchAuthBrowser(url)
            }
            "isNotifListenerEnabled" -> {
                result.success(isNotificationAccessGranted())
            }
            "openNotifListenerSettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                } catch (err: Exception) {
                    result.error("SETTINGS_ERROR", "Tidak dapat membuka Pengaturan Akses Notifikasi: ${err.message}", null)
                }
            }
            "getCapturedBankNotifs" -> {
                result.success(BankNotificationListenerService.readQueueJson(applicationContext))
            }
            "clearCapturedBankNotifs" -> {
                BankNotificationListenerService.clearQueue(applicationContext)
                result.success(true)
            }
            "setAllowedBankPackages" -> {
                val list = call.argument<List<String>>("packages") ?: emptyList()
                BankNotificationListenerService.setAllowedPackages(applicationContext, list.toSet())
                result.success(true)
            }
            "requestReminderPermission" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                    } else {
                        pendingNotifPermResult?.success(false)
                        pendingNotifPermResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_NOTIF_PERMISSION
                        )
                    }
                } else {
                    result.success(true)
                }
            }
            "scheduleDailyReminder" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val hour = call.argument<Int>("hour") ?: 20
                val minute = call.argument<Int>("minute") ?: 0
                val title = call.argument<String>("title") ?: "CatatUang"
                val body = call.argument<String>("body") ?: "Sudah catat transaksi hari ini?"
                ReminderScheduler.scheduleDaily(
                    context = applicationContext,
                    enabled = enabled,
                    hour = hour,
                    minute = minute,
                    title = title,
                    body = body
                )
                result.success(true)
            }
            "scheduleOneShotReminders" -> {
                @Suppress("UNCHECKED_CAST")
                val rawItems = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                ReminderScheduler.scheduleOneShots(applicationContext, rawItems)
                result.success(true)
            }
            "cancelAllReminders" -> {
                ReminderScheduler.cancelAll(applicationContext)
                result.success(true)
            }
            "startVoiceInput" -> {
                val locale = call.argument<String>("locale") ?: "id-ID"
                pendingVoiceResult?.success(null)
                pendingVoiceResult = result
                launchVoiceRecognizer(locale)
            }
            "stopVoiceInput" -> {
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun isNotificationAccessGranted(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        val pkg = applicationContext.packageName
        return enabled.split(":").any { entry ->
            entry.startsWith("$pkg/") || entry.contains(pkg)
        }
    }

    private fun handleIncomingNotifIntent(intent: Intent?) {
        val data = intent?.data ?: return
        if (data.scheme == "catatuang" && data.host == "notif") {
            val text = data.getQueryParameter("text")?.trim() ?: ""
            val title = data.getQueryParameter("title")?.trim()
                ?: data.getQueryParameter("source")?.trim()
                ?: "Notif Bank"
            if (text.isNotEmpty()) {
                BankNotificationListenerService.enqueueNotif(
                    context = applicationContext,
                    packageName = "shortcut.deeplink",
                    title = title,
                    text = text,
                    timestampMs = System.currentTimeMillis()
                )
            }
        }
    }

    private fun startCameraWithPermissionCheck() {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            launchCameraCapture()
        } else {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.CAMERA),
                REQ_CAMERA_PERMISSION
            )
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_CAMERA_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (granted) {
                launchCameraCapture()
            } else {
                pendingReceiptResult?.error(
                    "CAMERA_DENIED",
                    "Izin kamera ditolak. Kamu bisa memilih foto dari Galeri atau aktifkan izin kamera di Pengaturan.",
                    null
                )
                pendingReceiptResult = null
            }
        } else if (requestCode == REQ_NOTIF_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotifPermResult?.success(granted)
            pendingNotifPermResult = null
        }
    }

    private fun launchCameraCapture() {
        try {
            val dir = File(cacheDir, "receipts").apply { mkdirs() }
            val photoFile = File(dir, "receipt_${System.currentTimeMillis()}.jpg")
            val uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.fileprovider",
                photoFile
            )
            pendingPhotoUri = uri
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivityForResult(intent, REQ_CAMERA_CAPTURE)
        } catch (err: Exception) {
            pendingReceiptResult?.error("CAMERA_UNAVAILABLE", "Kamera tidak tersedia: ${err.message}", null)
            pendingReceiptResult = null
        }
    }

    private fun launchGalleryPicker() {
        try {
            val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                type = "image/*"
                addCategory(Intent.CATEGORY_OPENABLE)
            }
            startActivityForResult(Intent.createChooser(intent, "Pilih Foto Nota"), REQ_GALLERY_PICK)
        } catch (err: Exception) {
            pendingReceiptResult?.error("GALLERY_ERROR", "Gagal membuka galeri: ${err.message}", null)
            pendingReceiptResult = null
        }
    }

    @Suppress("DEPRECATION")
    private fun launchVoiceRecognizer(locale: String) {
        try {
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, locale)
                putExtra(RecognizerIntent.EXTRA_PROMPT, "Ucapkan transaksi, mis. kopi 29 ribu gopay")
            }
            startActivityForResult(intent, REQ_VOICE_INPUT)
        } catch (_: ActivityNotFoundException) {
            pendingVoiceResult?.error(
                "VOICE_UNAVAILABLE",
                "Layanan pengenalan suara Google tidak tersedia di perangkat ini.",
                null
            )
            pendingVoiceResult = null
        } catch (err: Exception) {
            pendingVoiceResult?.error(
                "VOICE_ERROR",
                "Gagal membuka mikrofon: ${err.message}",
                null
            )
            pendingVoiceResult = null
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_CAMERA_CAPTURE) {
            val uri = pendingPhotoUri
            pendingPhotoUri = null
            if (resultCode == Activity.RESULT_OK && uri != null) {
                runMlKitOcr(uri)
            } else {
                pendingReceiptResult?.success(null)
                pendingReceiptResult = null
            }
        } else if (requestCode == REQ_GALLERY_PICK) {
            val uri = data?.data
            if (resultCode == Activity.RESULT_OK && uri != null) {
                runMlKitOcr(uri)
            } else {
                pendingReceiptResult?.success(null)
                pendingReceiptResult = null
            }
        } else if (requestCode == REQ_VOICE_INPUT) {
            val cb = pendingVoiceResult
            pendingVoiceResult = null
            if (resultCode == Activity.RESULT_OK) {
                val spoken = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    ?.firstOrNull()
                    ?.trim()
                cb?.success(if (spoken.isNullOrEmpty()) null else spoken)
            } else {
                cb?.success(null)
            }
        }
    }

    private fun runMlKitOcr(imageUri: Uri) {
        val callback = pendingReceiptResult
        pendingReceiptResult = null
        if (callback == null) return

        try {
            val inputImage = InputImage.fromFilePath(this, imageUri)
            val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            recognizer.process(inputImage)
                .addOnSuccessListener { visionText ->
                    val lines = visionText.textBlocks.flatMap { block ->
                        block.lines.map { it.text }
                    }
                    callback.success(lines.joinToString("\n"))
                }
                .addOnFailureListener { err ->
                    callback.error("OCR_FAILED", err.localizedMessage ?: "Gagal membaca teks nota.", null)
                }
        } catch (err: Exception) {
            callback.error("OCR_ERROR", err.localizedMessage ?: "Gambar nota tidak dapat diproses.", null)
        }
    }

    private fun launchAuthBrowser(url: String) {
        val uri = Uri.parse(url)
        try {
            val customTabs = CustomTabsIntent.Builder()
                .setShowTitle(true)
                .build()
            customTabs.launchUrl(this, uri)
        } catch (_: Exception) {
            try {
                startActivity(Intent(Intent.ACTION_VIEW, uri))
            } catch (err: Exception) {
                awaitingBrowserReturn = false
                pendingAuthResult?.error("BROWSER_ERROR", "Tidak dapat membuka browser: ${err.message}", null)
                pendingAuthResult = null
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingNotifIntent(intent)
        val data = intent.data
        if (data != null && data.scheme == pendingAuthScheme && data.host == "auth" && pendingAuthResult != null) {
            awaitingBrowserReturn = false
            pendingAuthResult?.success(data.toString())
            pendingAuthResult = null
        }
    }

    override fun onResume() {
        super.onResume()
        if (awaitingBrowserReturn && pendingAuthResult != null) {
            window.decorView.postDelayed({
                if (awaitingBrowserReturn && pendingAuthResult != null) {
                    awaitingBrowserReturn = false
                    pendingAuthResult?.success(null)
                    pendingAuthResult = null
                }
            }, 600)
        }
    }
}
