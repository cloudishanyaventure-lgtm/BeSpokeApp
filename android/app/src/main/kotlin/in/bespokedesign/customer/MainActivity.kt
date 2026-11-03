package `in`.bespokedesign.customer

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.ParcelFileDescriptor
import com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest
import com.google.android.gms.auth.api.identity.Identity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var pendingHint: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bespoke/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "renderPdf" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val width = call.argument<Int>("width") ?: 1200
                        if (bytes == null) return@setMethodCallHandler result.error("args", "No PDF", null)
                        // Rendering is CPU-bound; keep it off the UI thread.
                        thread {
                            try {
                                val pages = renderPdf(bytes, width)
                                runOnUiThread { result.success(pages) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("pdf", e.message, null) }
                            }
                        }
                    }
                    "openUrl" -> {
                        try {
                            val url = call.argument<String>("url")!!
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "share" -> {
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                        }
                        startActivity(Intent.createChooser(send, null))
                        result.success(true)
                    }
                    "phoneHint" -> {
                        // One sheet at a time; an older caller just gets nothing.
                        pendingHint?.success(null)
                        pendingHint = result
                        Identity.getSignInClient(this)
                            .getPhoneNumberHintIntent(GetPhoneNumberHintIntentRequest.builder().build())
                            .addOnSuccessListener { intent ->
                                try {
                                    startIntentSenderForResult(intent.intentSender, PHONE_HINT, null, 0, 0, 0)
                                } catch (e: Exception) {
                                    finishHint(null)
                                }
                            }
                            // No SIM, no Play services, or the user turned hints off.
                            .addOnFailureListener { finishHint(null) }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("FlutterActivity still routes results here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PHONE_HINT) return
        // Cancelled sheets throw; that's just "no number".
        val number = try {
            Identity.getSignInClient(this).getPhoneNumberFromIntent(data)
        } catch (e: Exception) {
            null
        }
        finishHint(number)
    }

    private fun finishHint(number: String?) {
        pendingHint?.success(number)
        pendingHint = null
    }

    // Private PDFs never leave the app: written to cache, rendered, deleted.
    private fun renderPdf(bytes: ByteArray, width: Int): List<ByteArray> {
        val file = File.createTempFile("doc", ".pdf", cacheDir)
        try {
            file.writeBytes(bytes)
            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                PdfRenderer(fd).use { renderer ->
                    return (0 until renderer.pageCount).map { i ->
                        renderer.openPage(i).use { page ->
                            val height = width * page.height / page.width
                            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                            bitmap.eraseColor(Color.WHITE)
                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            ByteArrayOutputStream().also {
                                bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
                                bitmap.recycle()
                            }.toByteArray()
                        }
                    }
                }
            }
        } finally {
            file.delete()
        }
    }

    companion object {
        private const val PHONE_HINT = 4271
    }
}
