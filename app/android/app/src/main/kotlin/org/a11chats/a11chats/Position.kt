package org.a11chats.a11chats

import android.annotation.SuppressLint
import android.content.Context
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock

/** Bestimmt einmal, wo das Gerät gerade ist. Kommt ohne die Dienste von Google aus. */
object Position {
    private const val GOOD_ENOUGH = 25f
    private const val WAIT = 12_000L
    private const val STILL_VALID = 2 * 60_000_000_000L

    /** Ist der Standort in Android eingeschaltet? */
    fun available(c: Context): Boolean = manager(c).getProviders(true).any { it != LocationManager.PASSIVE_PROVIDER }

    /** Nimmt die erste genaue Position, sonst nach [WAIT] die beste. [done] bekommt null, wenn es keine gibt. */
    @SuppressLint("MissingPermission") // Bridge fragt vorher.
    fun find(c: Context, done: (Location?) -> Unit) {
        val manager = manager(c)
        val main = Handler(Looper.getMainLooper())
        var best: Location? = null
        var open = true
        lateinit var listener: LocationListener
        fun finish() {
            if (!open) return
            open = false
            main.removeCallbacksAndMessages(null)
            manager.removeUpdates(listener)
            done(best)
        }
        fun take(l: Location) {
            if (best.let { it == null || l.accuracy <= it.accuracy }) best = l
        }
        listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                take(location)
                if (location.hasAccuracy() && location.accuracy <= GOOD_ENOUGH) finish()
            }

            // Vor Android 11 stürzt die App ohne diese drei ab.
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        main.postDelayed(::finish, WAIT)
        var asked = false
        for (p in manager.getProviders(true)) {
            if (p == LocationManager.PASSIVE_PROVIDER) continue
            // Mit nur ungefährem Standort verweigern ältere Versionen GPS.
            runCatching {
                manager.getLastKnownLocation(p)
                    ?.takeIf { SystemClock.elapsedRealtimeNanos() - it.elapsedRealtimeNanos < STILL_VALID }
                    ?.let(::take)
                manager.requestLocationUpdates(p, 0L, 0f, listener, Looper.getMainLooper())
                asked = true
            }
        }
        if (!asked) finish()
    }

    private fun manager(c: Context) = c.getSystemService(LocationManager::class.java)
}
