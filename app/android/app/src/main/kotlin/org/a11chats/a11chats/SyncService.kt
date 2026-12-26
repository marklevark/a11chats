package org.a11chats.a11chats

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.PowerManager

/**
 * Hält die Verbindung zum eigenen Server, damit Nachrichten auch bei
 * geschlossener App ankommen. Ersetzt einen Push-Dienst fremder Anbieter.
 */
class SyncService : Service() {
    private var lock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val n = Notifications.connection(this)
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(Notifications.CONNECTION_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING)
        } else {
            startForeground(Notifications.CONNECTION_ID, n)
        }
        if (lock == null) {
            lock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "a11chats:sync").apply { acquire() }
        }
        // Nach einem Neustart des Geräts läuft die App noch nicht.
        Bridge.engine(this)
        return START_STICKY
    }

    override fun onDestroy() {
        lock?.release()
        lock = null
        super.onDestroy()
    }

    companion object {
        private const val PREF = "background"
        private fun prefs(c: Context) = c.getSharedPreferences("a11chats", Context.MODE_PRIVATE)

        fun wanted(c: Context) = prefs(c).getBoolean(PREF, false)

        fun start(c: Context) {
            prefs(c).edit().putBoolean(PREF, true).apply()
            // Im Hintergrund darf Android den Start ablehnen, dann klappt es beim nächsten Öffnen.
            runCatching { c.startForegroundService(Intent(c, SyncService::class.java)) }
        }

        fun stop(c: Context) {
            prefs(c).edit().putBoolean(PREF, false).apply()
            c.stopService(Intent(c, SyncService::class.java))
        }
    }
}

/** Nimmt die Verbindung nach Neustart oder Update wieder auf. */
class StartReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        if (SyncService.wanted(context)) SyncService.start(context)
    }
}
