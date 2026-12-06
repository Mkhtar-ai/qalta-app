package kz.qalta.qalta

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity нужен для окна отпечатка пальца (local_auth).
class MainActivity : FlutterFragmentActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kz.qalta/kaspi")
        // Новое уведомление Kaspi, пока приложение открыто → сразу говорим Flutter.
        KaspiListener.onNew = { ch.invokeMethod("new", null) }
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "isEnabled" -> {
                    val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners").orEmpty()
                    result.success(flat.split(":").any { it.startsWith("$packageName/") })
                }
                "openSettings" -> {
                    val cn = ComponentName(this, KaspiListener::class.java)
                    val i = if (Build.VERSION.SDK_INT >= 30) {
                        Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                            .putExtra(Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME, cn.flattenToString())
                    } else {
                        Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
                    }
                    try {
                        startActivity(i)
                    } catch (_: Exception) {
                        startActivity(Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS"))
                    }
                    result.success(null)
                }
                "openAppInfo" -> {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    )
                    result.success(null)
                }
                "sdk" -> result.success(Build.VERSION.SDK_INT)
                "takeQueue" -> result.success(KaspiListener.takeQueue(this))
                "recent" -> result.success(KaspiListener.recent(this))
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        KaspiListener.onNew = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
