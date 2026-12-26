package dev.pagewalker.pagewalker

import android.app.Activity
import android.content.Intent
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pagewalker/host")
            .setMethodCallHandler { call, result ->
                if (call.method == "storage") {
                    result.success(filesDir.absolutePath)
                } else if (call.method == "openText" && pending == null) {
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "text/plain"
                    }
                    pending = result
                    try {
                        startActivityForResult(intent, 23)
                    } catch (ex: Exception) {
                        pending = null
                        result.error("picker", ex.message, null)
                    }
                } else result.notImplemented()
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 23) return
        val result = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        Thread {
            try {
                val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME),
                    null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
                val bytes = contentResolver.openInputStream(uri)!!.use { input ->
                    val buf = ByteArray(4 * 1024 * 1024 + 1)
                    var total = 0
                    while (total < buf.size) {
                        val n = input.read(buf, total, buf.size - total)
                        if (n <= 0) break
                        total += n
                    }
                    require(total < buf.size) { "4 MB" }
                    buf.copyOf(total)
                }
                runOnUiThread { result.success(listOf(name ?: "TXT", bytes)) }
            } catch (ex: Exception) {
                runOnUiThread { result.error("read", ex.message, null) }
            }
        }.start()
    }
}
