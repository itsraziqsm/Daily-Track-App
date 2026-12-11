package id.grou.grou_sound

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * Nada dering notifikasi GroU.
 *
 * - `pickSystem`: pemilih nada dering bawaan sistem (tipe notifikasi).
 * - `pickFile`: memilih file audio, lalu menyalinnya ke MediaStore
 *   (Notifications/GroU) supaya sistem notifikasi bisa membacanya. File di
 *   penyimpanan privat aplikasi tidak bisa dibaca sistem.
 * - `delete`: menghapus salinan yang dibuat `pickFile`.
 * - `play` / `stop`: pratinjau.
 *
 * Hasil pemilih berupa map `{uri, title}`, atau null bila dibatalkan.
 */
class GrouSoundPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware,
    PluginRegistry.ActivityResultListener {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activityBinding: ActivityPluginBinding? = null
    private var pending: MethodChannel.Result? = null
    private var ringtone: Ringtone? = null
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "grou/sound")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        stopPreview()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickSystem" -> {
                val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                    putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, false)
                    putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Nada dering")
                    call.argument<String>("current")?.let {
                        putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(it))
                    }
                }
                launch(intent, REQUEST_SYSTEM, result)
            }
            "pickFile" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                    result.error("unsupported", "Mengunggah nada dering butuh Android 10 atau lebih baru.", null)
                    return
                }
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "audio/*"
                }
                launch(intent, REQUEST_FILE, result)
            }
            "delete" -> {
                val uri = call.argument<String>("uri")
                if (uri == null) {
                    result.success(false)
                    return
                }
                val target = Uri.parse(uri)
                // Hanya berkas MediaStore (salinan dari pickFile) yang boleh
                // dihapus lewat kanal ini.
                if (target.scheme != "content" || target.authority != MediaStore.AUTHORITY) {
                    result.success(false)
                    return
                }
                val deleted = try {
                    context.contentResolver.delete(target, null, null) > 0
                } catch (e: Exception) {
                    // Misalnya setelah aplikasi dipasang ulang: berkasnya bukan
                    // milik aplikasi ini lagi. Cukup dilepas dari pustaka.
                    false
                }
                result.success(deleted)
            }
            "play" -> {
                stopPreview()
                val uri = call.argument<String>("uri")
                val target = if (uri == null) {
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                } else {
                    Uri.parse(uri)
                }
                ringtone = try {
                    RingtoneManager.getRingtone(context, target)
                } catch (e: Exception) {
                    null
                }
                ringtone?.play()
                result.success(ringtone != null)
            }
            "stop" -> {
                stopPreview()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun stopPreview() {
        ringtone?.stop()
        ringtone = null
    }

    private fun launch(intent: Intent, code: Int, result: MethodChannel.Result) {
        val activity = activityBinding?.activity
        if (activity == null) {
            result.error("no_activity", "Aplikasi belum siap.", null)
            return
        }
        if (pending != null) {
            result.error("busy", "Pemilih lain masih terbuka.", null)
            return
        }
        pending = result
        try {
            activity.startActivityForResult(intent, code)
        } catch (e: ActivityNotFoundException) {
            pending = null
            result.error("unavailable", "Perangkat tidak punya pemilih yang cocok.", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_SYSTEM && requestCode != REQUEST_FILE) return false
        val result = pending ?: return true
        pending = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return true
        }
        if (requestCode == REQUEST_SYSTEM) {
            val uri = pickedRingtone(data)
            if (uri == null) {
                result.success(null)
            } else {
                val title = try {
                    RingtoneManager.getRingtone(context, uri)?.getTitle(context)
                } catch (e: Exception) {
                    null
                }
                result.success(mapOf("uri" to uri.toString(), "title" to (title ?: "Nada sistem")))
            }
            return true
        }
        val source = data.data
        if (source == null) {
            result.success(null)
            return true
        }
        // Menyalin bisa memakan waktu; jangan di thread utama.
        Thread {
            try {
                val imported = importAudio(source)
                main.post { result.success(imported) }
            } catch (e: Exception) {
                main.post { result.error("import_failed", e.message ?: "Gagal menyalin berkas.", null) }
            }
        }.start()
        return true
    }

    @Suppress("DEPRECATION")
    private fun pickedRingtone(data: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= 33) {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
        } else {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }

    private fun importAudio(source: Uri): Map<String, String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw UnsupportedOperationException("Butuh Android 10 atau lebih baru.")
        }
        val resolver = context.contentResolver
        var name = "Nada GroU"
        var size = -1L
        resolver.query(source, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (c.moveToFirst()) {
                if (!c.isNull(0)) name = c.getString(0)
                if (!c.isNull(1)) size = c.getLong(1)
            }
        }
        // Validasi masukan: hanya audio, ukuran wajar, nama tanpa pemisah
        // folder atau karakter kendali.
        val mime = resolver.getType(source) ?: "audio/mpeg"
        if (!mime.startsWith("audio/")) {
            throw IllegalArgumentException("Berkas yang dipilih bukan audio.")
        }
        if (size > MAX_AUDIO_BYTES) {
            throw IllegalArgumentException("Berkas terlalu besar untuk nada dering (maks. 20 MB).")
        }
        name = sanitizeName(name)
        val title = name.substringBeforeLast('.').ifBlank { name }

        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, name)
            put(MediaStore.Audio.Media.TITLE, title)
            put(MediaStore.Audio.Media.MIME_TYPE, mime)
            put(MediaStore.Audio.Media.RELATIVE_PATH, Environment.DIRECTORY_NOTIFICATIONS + "/GroU")
            put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val target = resolver.insert(collection, values)
            ?: throw IllegalStateException("Tidak bisa membuat berkas nada dering.")
        try {
            val output = resolver.openOutputStream(target)
                ?: throw IllegalStateException("Tidak bisa menulis berkas nada dering.")
            output.use { out ->
                val input = resolver.openInputStream(source)
                    ?: throw IllegalStateException("Berkas tidak bisa dibaca.")
                // Ukuran dari penyedia bisa kosong atau keliru, jadi batasnya
                // juga dihitung selama menyalin.
                input.use { copyLimited(it, out) }
            }
            resolver.update(target, ContentValues().apply {
                put(MediaStore.Audio.Media.IS_PENDING, 0)
            }, null, null)
        } catch (e: Exception) {
            resolver.delete(target, null, null)
            throw e
        }
        return mapOf("uri" to target.toString(), "title" to title)
    }

    private fun copyLimited(input: java.io.InputStream, out: java.io.OutputStream) {
        val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
        var total = 0L
        while (true) {
            val read = input.read(buffer)
            if (read < 0) break
            total += read
            if (total > MAX_AUDIO_BYTES) {
                throw IllegalArgumentException("Berkas terlalu besar untuk nada dering (maks. 20 MB).")
            }
            out.write(buffer, 0, read)
        }
    }

    /** Nama berkas yang aman: tanpa pemisah folder, karakter kendali, atau "..". */
    private fun sanitizeName(raw: String): String {
        val cleaned = raw
            .replace(Regex("[\\\\/:*?\"<>|\\p{Cntrl}]"), "_")
            .replace("..", "_")
            .trim()
            .take(MAX_NAME_LENGTH)
        return cleaned.ifBlank { "Nada GroU" }
    }

    companion object {
        private const val REQUEST_SYSTEM = 47011
        private const val REQUEST_FILE = 47012
        private const val MAX_AUDIO_BYTES = 20L * 1024 * 1024
        private const val MAX_NAME_LENGTH = 80
    }
}
