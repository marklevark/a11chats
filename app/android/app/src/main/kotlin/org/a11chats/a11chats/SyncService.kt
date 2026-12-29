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
 * Mit Push über Google läuft er nur kurz, solange im Hintergrund etwas zu tun ist.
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
        running = this
        // Nach einem Neustart des Geräts läuft die App noch nicht.
        Bridge.engine(this)
        // Erst hier beenden: vor startForeground würde Android die App dafür abstürzen lassen.
        if (!needed(this)) end()
        return if (wanted(this)) START_STICKY else START_NOT_STICKY
    }

    /** Ab jetzt zählt der Dienst als beendet. Kommt gleich wieder etwas zu tun, startet ein neuer. */
    private fun end() {
        running = null
        stopSelf()
    }

    override fun onDestroy() {
        lock?.release()
        lock = null
        // Ein Nachfolger kann schon laufen.
        if (running === this) running = null
        super.onDestroy()
    }

    companion object {
        private const val PREF = "background"
        private var running: SyncService? = null

        /** Wer den Dienst gerade vorübergehend braucht. Nur aus dem Hauptthread benutzen. */
        private val holders = mutableSetOf<Any>()
        private fun prefs(c: Context) = c.getSharedPreferences("a11chats", Context.MODE_PRIVATE)

        fun wanted(c: Context) = prefs(c).getBoolean(PREF, false)

        private fun needed(c: Context) = wanted(c) || holders.isNotEmpty()

        fun start(c: Context) {
            prefs(c).edit().putBoolean(PREF, true).apply()
            update(c)
        }

        fun stop(c: Context) {
            prefs(c).edit().putBoolean(PREF, false).apply()
            update(c)
        }

        fun hold(c: Context, who: Any) {
            holders += who
            update(c)
        }

        fun release(c: Context, who: Any) {
            holders -= who
            update(c)
        }

        private fun update(c: Context) {
            if (!needed(c)) running?.end()
            // Im Hintergrund darf Android den Start ablehnen, dann klappt es beim nächsten Öffnen.
            else if (running == null) runCatching { c.startForegroundService(Intent(c, SyncService::class.java)) }
        }
    }
}

/** Nimmt die Verbindung nach Neustart oder Update wieder auf. */
class StartReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        if (SyncService.wanted(context)) SyncService.start(context)
        Push.restoreAlarm(context)
    }
}
