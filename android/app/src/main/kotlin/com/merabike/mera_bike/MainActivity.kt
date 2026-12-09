package com.merabike.mera_bike

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// Backs lib/data/android_bridge.dart with no packages: the system Save as /
/// Open dialogs, the share sheet (or WhatsApp directly), the "Log refuel"
/// home-screen shortcut, and the home-screen widget's summary.
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private var pendingResult: MethodChannel.Result? = null
    private var pendingText: String? = null
    private var launchAction: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        launchAction = shortcutAction(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "merabike/android")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "saveAs" -> startPicker(result, SAVE_REQUEST, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/json"
                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("fileName"))
                }, call.argument<String>("text"))
                "open" -> startPicker(result, OPEN_REQUEST, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    // Some file providers don't label .json files, so allow any.
                    type = "*/*"
                }, null)
                "shareImage" -> {
                    try {
                        shareImage(
                            call.argument("png")!!,
                            call.argument("text") ?: "",
                            call.argument("package"),
                        )
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("share", e.message, null)
                    }
                }
                "updateWidget" -> {
                    MileageWidget.update(
                        this,
                        call.argument("value") ?: "",
                        call.argument("detail") ?: "",
                        // ARGB as a Long: Dart ints above 2^31 arrive as Long.
                        call.argument<Number>("color")?.toLong()?.toInt(),
                    )
                    result.success(null)
                }
                "takeLaunchAction" -> {
                    result.success(launchAction)
                    launchAction = null
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        shortcutAction(intent)?.let { channel.invokeMethod("shortcut", it) }
    }

    private fun shortcutAction(intent: Intent?): String? =
        if (intent?.action == LOG_REFUEL_ACTION) "logRefuel" else null

    private fun startPicker(result: MethodChannel.Result, request: Int, intent: Intent, text: String?) {
        if (pendingResult != null) {
            result.error("busy", "A file dialog is already open", null)
            return
        }
        pendingResult = result
        pendingText = text
        startActivityForResult(intent, request)
    }

    // FlutterActivity is a plain Activity (not a ComponentActivity), so this
    // callback is how picker results come back.
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAVE_REQUEST && requestCode != OPEN_REQUEST) return
        val result = pendingResult ?: return
        val text = pendingText
        pendingResult = null
        pendingText = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE_REQUEST) false else null)
            return
        }
        try {
            if (requestCode == SAVE_REQUEST) {
                contentResolver.openOutputStream(uri, "w")!!.use {
                    it.write((text ?: "").toByteArray(Charsets.UTF_8))
                }
                result.success(true)
            } else {
                val bytes = contentResolver.openInputStream(uri)!!.use { it.readBytes() }
                result.success(bytes.toString(Charsets.UTF_8))
            }
        } catch (e: Exception) {
            result.error("io", e.message, null)
        }
    }

    /// Shares straight to [target] (a package such as WhatsApp) when it is
    /// installed; otherwise, or with no target, opens the share sheet.
    private fun shareImage(png: ByteArray, text: String, target: String?) {
        val dir = File(cacheDir, "shared").apply { mkdirs() }
        val file = File(dir, "merabike-mileage.png").apply { writeBytes(png) }
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        if (target != null) {
            try {
                startActivity(Intent(send).setPackage(target))
                return
            } catch (e: ActivityNotFoundException) {
                // Not installed: fall back to the share sheet.
            }
        }
        startActivity(Intent.createChooser(send, "Share your mileage"))
    }

    companion object {
        private const val SAVE_REQUEST = 4101
        private const val OPEN_REQUEST = 4102
        const val LOG_REFUEL_ACTION = "com.merabike.mera_bike.LOG_REFUEL"
    }
}
