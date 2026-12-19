package id.grou.grou_widget

import android.content.Context
import android.content.Intent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * Jembatan widget layar utama GroU.
 *
 * - `update`: menyimpan data widget (JSON) lalu menggambar ulang widget.
 * - `takeLaunchAction`: aksi dari widget yang membuka aplikasi (sekali
 *   ambil), mis. `quick_expense`; null bila tidak ada.
 *
 * Saat aplikasi sudah berjalan dan widget diketuk, sisi Dart diberi tahu
 * lewat `actionAvailable`, lalu mengambil aksinya dengan `takeLaunchAction`.
 */
class GrouWidgetPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware,
    PluginRegistry.NewIntentListener {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingAction: String? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "grou/widget")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addOnNewIntentListener(this)
        // Aplikasi dibuka dingin dari widget.
        consume(binding.activity.intent, notify = false)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding = null
    }

    override fun onNewIntent(intent: Intent): Boolean {
        return consume(intent, notify = true)
    }

    private fun consume(intent: Intent?, notify: Boolean): Boolean {
        val action = intent?.getStringExtra(WidgetRenderer.EXTRA_ACTION) ?: return false
        // Dihapus supaya rotasi layar atau kembali dari recents tidak
        // mengulang aksinya.
        intent.removeExtra(WidgetRenderer.EXTRA_ACTION)
        pendingAction = action
        if (notify) channel.invokeMethod("actionAvailable", null)
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "update" -> {
                WidgetRenderer.save(context, call.argument<String>("data"))
                result.success(null)
            }
            "takeLaunchAction" -> {
                val action = pendingAction
                pendingAction = null
                result.success(action)
            }
            else -> result.notImplemented()
        }
    }
}
