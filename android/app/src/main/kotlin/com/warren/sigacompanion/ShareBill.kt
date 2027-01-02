package com.warren.sigacompanion

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// Lets the app the user picks read the picture, and nothing else. A class of
/// its own, so it cannot clash with the provider of a plugin.
class ShareBillProvider : FileProvider()

/// Hands the picture of a bill to Android's share sheet. Used by
/// share_service.dart.
class ShareBill(private val activity: Activity) {
    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "com.warren.sigacompanion/share")
            .setMethodCallHandler { call, result ->
                if (call.method != "image") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val png = call.arguments as ByteArray
                Thread {
                    val saved = runCatching { save(png) }
                    activity.runOnUiThread {
                        saved.mapCatching { open(it) }.fold(
                            { result.success(null) },
                            { result.error("failed", it.message, null) },
                        )
                    }
                }.start()
            }
    }

    /// Keeps only the newest picture. Each has a new name, as other apps may
    /// remember what they saw under an old one.
    private fun save(png: ByteArray): File {
        val folder = File(activity.cacheDir, "shared_bill")
        folder.deleteRecursively()
        check(folder.mkdirs()) { "No folder for the picture." }
        return File(folder, "bill-${System.currentTimeMillis()}.png").apply { writeBytes(png) }
    }

    private fun open(picture: File) {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.share", picture)
        val intent = Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // Carries the permission to read, and lets the share sheet show the picture.
        intent.clipData = ClipData.newRawUri(null, uri)
        activity.startActivity(Intent.createChooser(intent, null))
    }
}
