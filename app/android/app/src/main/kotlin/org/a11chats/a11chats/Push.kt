package org.a11chats.a11chats

import android.app.AlarmManager
import android.app.Application
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import org.json.JSONObject
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class App : Application() {
    override fun onCreate() {
        super.onCreate()
        Push.init(this)
    }
}

/**
 * Wecksignal über Google, nur wenn der eigene Server es anbietet. Die Zugangsdaten kommen von
 * dort und stehen deshalb nicht in der App. Ohne sie nimmt sie keinen Kontakt zu Google auf.
 */
object Push {
    private const val CONFIG = "pushConfig"
    private const val ID = "pushId"
    private const val ALARM = "alarm"
    private val main = Handler(Looper.getMainLooper())
    private val waiting = mutableListOf<(String?) -> Unit>()

    private fun prefs(c: Context) = c.getSharedPreferences("a11chats", Context.MODE_PRIVATE)

    fun init(c: Context) {
        val j = prefs(c).getString(CONFIG, null)?.let(::JSONObject) ?: return
        if (FirebaseApp.getApps(c).isNotEmpty()) return
        FirebaseApp.initializeApp(c, FirebaseOptions.Builder().setProjectId(j.getString("project"))
            .setGcmSenderId(j.getString("sender")).setApplicationId(j.getString("app")).setApiKey(j.getString("key")).build())
    }

    /** Meldet das Gerät bei Google an. [done] bekommt die Kennung, oder null, wenn es nicht geht. */
    fun register(c: Context, config: Map<String, String>, done: (String?) -> Unit) {
        val text = JSONObject(config.toSortedMap() as Map<*, *>).toString()
        val same = prefs(c).getString(CONFIG, null) == text
        if (!same) {
            FirebaseApp.getApps(c).forEach { it.delete() }
            prefs(c).edit().putString(CONFIG, text).remove(ID).apply()
        }
        // Ist Google gerade nicht erreichbar, gilt die bisherige Kennung weiter.
        val known = { prefs(c).getString(ID, null) }
        var open = true
        lateinit var finish: (String?) -> Unit
        finish = { id ->
            if (open) {
                open = false
                waiting.remove(finish)
                done(id)
            }
        }
        waiting += finish
        main.postDelayed({ finish(known()) }, 20_000)
        runCatching {
            init(c)
            FirebaseMessaging.getInstance().apply {
                isAutoInitEnabled = true
                register().addOnCompleteListener { t ->
                    // Die Kennung selbst kommt über PushService.onRegistered, meist kurz danach.
                    main.postDelayed({ finish(known()) }, if (t.isSuccessful) 5_000 else 0)
                }
            }
        }.onFailure { finish(known()) }
    }

    fun registered(c: Context, id: String) {
        prefs(c).edit().putString(ID, id).apply()
        main.post { waiting.toList().forEach { it(id) } }
    }

    fun unregister(c: Context) {
        alarm(c, null)
        if (prefs(c).getString(CONFIG, null) == null) return
        runCatching {
            init(c)
            FirebaseMessaging.getInstance().apply {
                isAutoInitEnabled = false
                unregister()
            }
        }
        prefs(c).edit().remove(CONFIG).remove(ID).apply()
    }

    /** Weckt die App auch ohne Signal, für zurückgestellte Chats. */
    fun alarm(c: Context, at: Long?) {
        val m = c.getSystemService(AlarmManager::class.java)
        val intent = PendingIntent.getBroadcast(c, 0, Intent(c, AlarmReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (at == null) {
            prefs(c).edit().remove(ALARM).apply()
            m.cancel(intent)
        } else {
            prefs(c).edit().putLong(ALARM, at).apply()
            m.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }

    /** Nach einem Neustart hat Android den Wecker vergessen. */
    fun restoreAlarm(c: Context) = prefs(c).getLong(ALARM, 0).let { if (it > 0) alarm(c, it) }
}

class PushService : FirebaseMessagingService() {
    override fun onRegistered(installationId: String) = Push.registered(applicationContext, installationId)

    override fun onMessageReceived(message: RemoteMessage) = wake(message.originalPriority == RemoteMessage.PRIORITY_HIGH)

    /** Es kamen mehr Signale, als Google aufhebt. */
    override fun onDeletedMessages() = wake(true)

    private fun wake(urgent: Boolean) {
        val done = CountDownLatch(1)
        Handler(Looper.getMainLooper()).post { Bridge.wake(applicationContext, urgent) { done.countDown() } }
        // So lange hält Android das Gerät für uns wach. Dauert es länger, übernimmt SyncService.
        done.await(9, TimeUnit.SECONDS)
    }
}

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Bridge.work(context.applicationContext, "wake", emptyMap(), goAsync())
    }
}
