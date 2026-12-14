package com.wirespot.app.platform

import android.content.Context
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class UpdateInstallerChannelHandler(
    private val context: Context,
    private val binaryMessenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null

    fun attach() {
        channel = MethodChannel(binaryMessenger, "com.wirespot.app/update").also {
            it.setMethodCallHandler(this)
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "installApk") return result.notImplemented()
        val path = call.argument<String>("path")
        if (path.isNullOrBlank()) return result.error("INVALID_PATH", "APK path is missing", null)
        val file = File(path)
        if (!file.exists()) return result.error("MISSING_APK", "Downloaded APK was not found", null)
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(intent)
        result.success(null)
    }
}
