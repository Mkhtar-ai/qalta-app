package kz.qalta.qalta

import android.app.Notification
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

/**
 * Читает уведомления банка Kaspi и складывает их в очередь на телефоне.
 * Qalta забирает очередь, когда открыта (или сразу, если уже открыта),
 * разбирает сумму и магазин и записывает трату.
 *
 * Доступ включает сам пользователь: Настройки → Доступ к уведомлениям → Qalta.
 */
class KaspiListener : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        try {
            handle(this, sbn)
        } catch (_: Throwable) {
            // Никогда не роняем службу из-за одного странного уведомления.
        }
    }

    companion object {
        private const val PREFS = "qalta_capture"
        private const val QUEUE = "queue"
        private const val LOG = "log"
        private const val SEEN = "seen"

        /** Пакеты приложений Kaspi. Плюс всё, где в имени есть «kaspi». */
        private val PACKAGES = setOf("kz.kaspi.mobile", "kz.kaspi.kaspi")

        /** Если Qalta открыта, сюда приходит новое уведомление сразу. */
        @Volatile
        var onNew: ((Map<String, Any>) -> Unit)? = null

        fun isKaspi(pkg: String) = pkg in PACKAGES || pkg.lowercase().contains("kaspi")

        private fun handle(ctx: Context, sbn: StatusBarNotification) {
            if (!isKaspi(sbn.packageName)) return
            val n = sbn.notification
            if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
            val ex = n.extras
            val title = ex.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
            val text = (ex.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: ex.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
            if (title.isBlank() && text.isBlank()) return

            val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            synchronized(this) {
                // Одно и то же уведомление Android может прислать несколько раз (обновление).
                val key = "${sbn.packageName}|$title|$text".hashCode().toString()
                val seen = JSONArray(prefs.getString(SEEN, "[]"))
                for (i in 0 until seen.length()) if (seen.optString(i) == key) return
                seen.put(key)
                while (seen.length() > 200) seen.remove(0)

                val item = JSONObject()
                    .put("id", "${sbn.postTime}_$key")
                    .put("pkg", sbn.packageName)
                    .put("title", title)
                    .put("text", text)
                    .put("time", sbn.postTime)

                val queue = JSONArray(prefs.getString(QUEUE, "[]")).put(item)
                while (queue.length() > 100) queue.remove(0)
                val log = JSONArray(prefs.getString(LOG, "[]")).put(item)
                while (log.length() > 15) log.remove(0)

                prefs.edit()
                    .putString(SEEN, seen.toString())
                    .putString(QUEUE, queue.toString())
                    .putString(LOG, log.toString())
                    .apply()
            }
            val cb = onNew ?: return
            Handler(Looper.getMainLooper()).post { cb(mapOf("live" to true)) }
        }

        private fun toList(json: String?): List<Map<String, Any>> {
            val arr = JSONArray(json ?: "[]")
            return (0 until arr.length()).map { i ->
                val o = arr.getJSONObject(i)
                mapOf(
                    "id" to o.optString("id"),
                    "pkg" to o.optString("pkg"),
                    "title" to o.optString("title"),
                    "text" to o.optString("text"),
                    "time" to o.optLong("time"),
                )
            }
        }

        /** Отдаёт новые уведомления и очищает очередь. */
        @Synchronized
        fun takeQueue(ctx: Context): List<Map<String, Any>> {
            val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val list = toList(prefs.getString(QUEUE, "[]"))
            prefs.edit().putString(QUEUE, "[]").apply()
            return list
        }

        /** Последние уведомления Kaspi (для экрана проверки). */
        fun recent(ctx: Context): List<Map<String, Any>> =
            toList(ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(LOG, "[]")).reversed()
    }
}
