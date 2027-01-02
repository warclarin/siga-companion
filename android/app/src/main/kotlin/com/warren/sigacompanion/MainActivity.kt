package com.warren.sigacompanion

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /// What the app is waiting for while the phone's file picker is open.
    private var fileResult: MethodChannel.Result? = null
    private var textToSave: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ShareBill(this).register(flutterEngine.dartExecutor.binaryMessenger)
        BillsWidget.connect(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // Opens another app by its package name. Used by wallet_service.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.warren.sigacompanion/apps")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val intent = packageManager.getLaunchIntentForPackage(call.arguments as String)
                if (intent != null) startActivity(intent)
                result.success(intent != null)
            }
        // Saves and opens backups. Used by backup_files.dart. The user picks the
        // place, so this needs no permission.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.warren.sigacompanion/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save" -> {
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        pickFile(intent, SAVE, result, call.argument<String>("text"))
                    }
                    // File managers disagree on the type of a .json file.
                    "open" -> pickFile(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"), OPEN, result, null)
                    else -> result.notImplemented()
                }
            }
    }

    private fun pickFile(intent: Intent, request: Int, result: MethodChannel.Result, text: String?) {
        if (fileResult != null) {
            result.error("busy", "The file picker is already open.", null)
            return
        }
        try {
            startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), request)
            fileResult = result
            textToSave = text
        } catch (error: ActivityNotFoundException) {
            result.error("no_picker", error.message, null)
        }
    }

    @Deprecated("FlutterActivity has no newer way to get a result.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE && requestCode != OPEN) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = fileResult
        val text = textToSave
        fileResult = null
        textToSave = null
        val uri = data?.data?.takeIf { resultCode == Activity.RESULT_OK }
        if (uri == null) {
            result?.success(null)
            return
        }
        // The place can be a slow one, such as a cloud drive.
        Thread {
            try {
                val answer: Any = if (requestCode == SAVE) {
                    // The phone closed the app in the meantime: nothing to save.
                    save(uri, checkNotNull(text))
                } else {
                    read(uri)
                }
                runOnUiThread { result?.success(answer) }
            } catch (error: Exception) {
                // An empty or half-written file would pass for a backup.
                if (requestCode == SAVE) {
                    runCatching { DocumentsContract.deleteDocument(contentResolver, uri) }
                }
                runOnUiThread { result?.error("failed", error.message, null) }
            }
        }.start()
    }

    private fun save(uri: Uri, text: String): Boolean {
        checkNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(text.toByteArray()) }
        return true
    }

    private fun read(uri: Uri): String =
        checkNotNull(contentResolver.openInputStream(uri)).use { input ->
            val bytes = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                bytes.write(buffer, 0, count)
                // Not a backup: years of bills take far less.
                check(bytes.size() <= MAX_BYTES) { "The file is too large." }
            }
            bytes.toString("UTF-8")
        }

    private companion object {
        const val SAVE = 7101
        const val OPEN = 7102
        const val MAX_BYTES = 10 * 1024 * 1024
    }
}
