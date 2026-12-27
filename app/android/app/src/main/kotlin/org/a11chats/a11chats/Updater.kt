package org.a11chats.a11chats

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import java.io.File
import java.security.MessageDigest

/** Installiert eine geladene neue Version. Android nimmt sie nur mit derselben Signatur an. */
object Updater {
    @Volatile var session = -1
        private set

    fun info(c: Context) = mapOf(
        "version" to c.packageManager.getPackageInfo(c.packageName, 0).versionName,
        "abis" to Build.SUPPORTED_ABIS.toList())

    /** Liefert false, wenn die Datei nicht zur Prüfsumme passt. Alles Weitere meldet [UpdateReceiver]. */
    fun install(c: Context, path: String, sha256: String?): Boolean {
        val file = File(path)
        val installer = c.packageManager.packageInstaller
        session = -1
        installer.mySessions.forEach { runCatching { installer.abandonSession(it.sessionId) } }
        val id = installer.createSession(PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(c.packageName)
            setSize(file.length())
            // Der Tipp auf „Aktualisieren“ genügt. Wo Android das nicht zulässt, fragt es selbst nach.
            if (Build.VERSION.SDK_INT >= 31) setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        })
        installer.openSession(id).use { s ->
            val digest = MessageDigest.getInstance("SHA-256")
            file.inputStream().use { from ->
                s.openWrite("a11chats.apk", 0, file.length()).use { to ->
                    val buffer = ByteArray(1 shl 16)
                    while (true) {
                        val n = from.read(buffer)
                        if (n < 0) break
                        digest.update(buffer, 0, n)
                        to.write(buffer, 0, n)
                    }
                    s.fsync(to)
                }
            }
            if (sha256 != null && digest.digest().joinToString("") { "%02x".format(it) } != sha256) {
                s.abandon()
                return false
            }
            session = id
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            s.commit(PendingIntent.getBroadcast(c, id, Intent(c, UpdateReceiver::class.java), flags).intentSender)
        }
        return true
    }
}

/** Rückmeldung von Android. Nach einer gelungenen Installation ist die App schon beendet. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -2) != Updater.session) return
        val state = when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_SUCCESS -> return
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val ask = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                val shown = ask != null && runCatching {
                    (Bridge.activity ?: context).startActivity(ask.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }.isSuccess
                if (shown) "confirm" else "failed"
            }
            PackageInstaller.STATUS_FAILURE_ABORTED -> "aborted"
            PackageInstaller.STATUS_FAILURE_CONFLICT, PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> "conflict"
            PackageInstaller.STATUS_FAILURE_STORAGE -> "storage"
            else -> "failed"
        }
        Bridge.send("update", mapOf("state" to state))
    }
}
