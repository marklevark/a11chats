package org.a11chats.a11chats

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import kotlin.concurrent.thread

/** Verbindet die Flutter-App mit den Funktionen des Geräts. */
@SuppressLint("StaticFieldLeak") // Die Activity meldet sich in onDestroy selbst ab.
object Bridge {
    const val WEB_LOGIN = 71
    const val STICKER_FOLDER = 75
    const val SAVE_FILE = 77
    private const val ASK_NOTIFICATIONS = 72
    private const val ASK_CONTACTS = 73
    private const val ASK_MICROPHONE = 74
    private const val ASK_CAMERA = 75
    private const val ASK_LOCATION = 76

    var activity: Activity? = null
    private var engine: FlutterEngine? = null
    private lateinit var channel: MethodChannel
    private lateinit var app: Context
    private var pending: MethodChannel.Result? = null
    private var unsaved: MethodCall? = null
    private var startRoom: String? = null
    private var ready = false

    /** Aufträge, die warten, bis die App nach dem Start wieder angemeldet ist. */
    private var early: MutableList<() -> Unit>? = mutableListOf()
    private val main = Handler(Looper.getMainLooper())

    fun engine(context: Context): FlutterEngine = engine ?: run {
        app = context.applicationContext
        Incoming.clean(app)
        FlutterEngine(app).also {
            channel = MethodChannel(it.dartExecutor.binaryMessenger, "a11chats/device")
            channel.setMethodCallHandler(::handle)
            it.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
            engine = it
        }
    }

    /** Ruft die App auf. [done] meldet, wann sie fertig ist. */
    fun send(method: String, args: Map<String, Any?>, done: () -> Unit = {}) {
        channel.invokeMethod(method, args, object : MethodChannel.Result {
            override fun success(result: Any?) = done()
            override fun error(code: String, message: String?, details: Any?) = done()
            override fun notImplemented() = done()
        })
    }

    /**
     * Lässt die App im Hintergrund etwas erledigen und startet sie dafür, falls nötig.
     * [done] bekommt true, wenn es geklappt hat.
     */
    fun work(c: Context, method: String, args: Map<String, Any?>, done: (Boolean) -> Unit) {
        val holder = Any()
        SyncService.hold(c, holder)
        var open = true
        val finish = { ok: Boolean ->
            if (open) {
                open = false
                done(ok)
                SyncService.release(c, holder)
            }
        }
        main.postDelayed({ finish(false) }, 90_000)
        engine(c)
        val run = {
            channel.invokeMethod(method, args, object : MethodChannel.Result {
                override fun success(result: Any?) = finish(result != false)
                override fun error(code: String, message: String?, details: Any?) = finish(false)
                override fun notImplemented() = finish(false)
            })
        }
        early?.add(run) ?: run()
    }

    /** Wie [work] für Empfänger. Die dürfen nur kurz arbeiten, danach hält SyncService die App am Laufen. */
    fun work(c: Context, method: String, args: Map<String, Any?>, wait: BroadcastReceiver.PendingResult) {
        var open = true
        val finish = { if (open) { open = false; wait.finish() } }
        main.postDelayed(finish, 8_000)
        work(c, method, args) { _ -> finish() }
    }

    /** Holt neue Nachrichten ab. [urgent] heißt, dass es etwas zu melden gibt. */
    fun wake(c: Context, urgent: Boolean, done: () -> Unit) = work(c, "wake", emptyMap()) { ok ->
        if (ok) Notifications.cancelUnknown(c) else if (urgent) Notifications.unknown(c)
        done()
    }

    fun openFrom(intent: Intent?, resolver: ContentResolver) {
        val room = intent?.getStringExtra("room")
            ?: intent?.data?.takeIf { it.authority == "com.android.contacts" }?.let { Contacts.roomOf(resolver, it) }
            ?: return
        intent?.removeExtra("room")
        intent?.data = null
        if (ready) send("open", mapOf("room" to room)) else startRoom = room
    }

    /** Eine andere App hat etwas geteilt. Läuft die App noch nicht, fragt sie beim Start selbst nach. */
    fun shared() {
        if (engine != null) send("shared", emptyMap())
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialRoom" -> {
                ready = true
                result.success(startRoom)
                startRoom = null
            }
            "askNotifications" ->
                if (Build.VERSION.SDK_INT < 33) result.success(Notifications.allowed(app))
                else ask(result, ASK_NOTIFICATIONS, Manifest.permission.POST_NOTIFICATIONS)
            "askContacts" -> ask(result, ASK_CONTACTS, Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS)
            "askMicrophone" -> ask(result, ASK_MICROPHONE, Manifest.permission.RECORD_AUDIO)
            "askCamera" -> ask(result, ASK_CAMERA, Manifest.permission.CAMERA)
            "askLocation" -> askLocation(result)
            "location" ->
                if (!Position.available(app)) result.error("off", null, null)
                else Position.find(app) { l ->
                    result.success(l?.let {
                        mapOf("lat" to it.latitude, "lon" to it.longitude,
                            "accuracy" to if (it.hasAccuracy()) it.accuracy.toDouble() else null)
                    })
                }
            "ready" -> {
                early?.also { early = null }?.forEach { it() }
                result.success(null)
            }
            "permissions" -> result.success(mapOf(
                "notifications" to Notifications.allowed(app),
                "contacts" to granted(arrayOf(Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS)),
                "microphone" to granted(arrayOf(Manifest.permission.RECORD_AUDIO)),
                "camera" to granted(arrayOf(Manifest.permission.CAMERA)),
                "location" to granted(arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION)))
                // Mit Push über Google ist diese Ausnahme nicht nötig.
                + if (SyncService.wanted(app)) mapOf("battery" to batteryExempt()) else emptyMap())
            "openSettings" -> {
                val i = if (call.argument<String>("page") == "notifications" && Build.VERSION.SDK_INT >= 26)
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, app.packageName)
                else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${app.packageName}"))
                activity?.startActivity(i)
                result.success(null)
            }
            "pinChat" -> result.success(Shortcuts.pin(app, call.argument<String>("room")!!, call.argument<String>("name")!!,
                call.argument<ByteArray>("picture")))
            "share" -> {
                activity?.let {
                    ShareProvider.share(it, call.argument<String>("name")!!, call.argument<String>("mime")!!,
                        call.argument<ByteArray>("bytes")!!)
                }
                result.success(activity != null)
            }
            "saveFile" -> {
                val a = activity
                if (a == null || pending != null) return result.success(null)
                pending = result
                unsaved = call
                @Suppress("DEPRECATION")
                runCatching {
                    a.startActivityForResult(SavedFiles.choose(call.argument<String>("name")!!, call.argument<String>("mime")!!), SAVE_FILE)
                }.onFailure {
                    pending = null
                    unsaved = null
                    result.error("fehler", it.javaClass.simpleName, null)
                }
            }
            "keepFile" -> work(result) { SavedFiles.keep(app, Uri.parse(call.argument<String>("uri")!!)) }
            "fileExists" -> work(result) { SavedFiles.exists(app, Uri.parse(call.argument<String>("uri")!!)) }
            "openFile" -> {
                val a = activity ?: return result.success(null)
                work(result) { SavedFiles.open(a, Uri.parse(call.argument<String>("uri")!!), call.argument<String>("mime")!!) }
            }
            "takeShared" -> work(result) { Incoming.take(app) }
            "copyShared" -> work(result) {
                Incoming.copy(app, Uri.parse(call.argument<String>("uri")!!), call.argument<Number>("limit")!!.toLong())
            }
            "sharedThumbnail" -> work(result) { Incoming.thumbnail(app, Uri.parse(call.argument<String>("uri")!!)) }
            "videoFrame" -> work(result) { Incoming.frame(call.argument<String>("path")!!) }
            "askStickerFolder" -> {
                val a = activity
                if (a == null || pending != null) return result.success(false)
                pending = result
                @Suppress("DEPRECATION")
                runCatching { a.startActivityForResult(Stickers.choose(), STICKER_FOLDER) }.onFailure { stickerFolderResult(null) }
            }
            "stickers" -> work(result) { Stickers.list(app) }
            "readSticker" -> work(result) { Stickers.read(app, Uri.parse(call.argument<String>("uri")!!)) }
            "shareTargets" -> work(result) { Shortcuts.setTargets(app, call.argument<List<Map<String, Any?>>>("chats")!!) }
            "chatUsed" -> work(result) { Shortcuts.used(app, call.argument<String>("room")!!) }
            "appInfo" -> result.success(Updater.info(app))
            "installUpdate" -> work(result) { Updater.install(app, call.argument<String>("path")!!, call.argument<String>("sha256")) }
            "startBackground" -> { SyncService.start(app); result.success(null) }
            // Mit Push über Google braucht es die dauerhafte Verbindung nicht.
            "pauseBackground" -> { SyncService.stop(app); result.success(null) }
            "hold" -> {
                if (call.argument<Boolean>("on") == true) SyncService.hold(app, this) else SyncService.release(app, this)
                result.success(null)
            }
            "registerPush" -> Push.register(app, call.argument<Map<String, String>>("config")!!, result::success)
            "unregisterPush" -> { Push.unregister(app); result.success(null) }
            "alarm" -> { Push.alarm(app, call.argument<Number>("at")?.toLong()); result.success(null) }
            "shown" -> result.success(Notifications.rooms(app))
            "stopBackground" -> {
                SyncService.stop(app)
                Notifications.clear(app)
                work(result) { Shortcuts.clear(app) }
            }
            "batteryExempt" -> result.success(batteryExempt())
            "askBatteryExempt" -> {
                @SuppressLint("BatteryLife") // Ohne Push-Dienst braucht die Verbindung diese Ausnahme.
                val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${app.packageName}"))
                activity?.startActivity(i)
                result.success(null)
            }
            "notify" -> { Notifications.show(app, call); result.success(null) }
            "notifyCall" -> { Notifications.call(app, call); result.success(null) }
            "cancelCall" -> { Notifications.cancelCall(app, call.argument<String>("room")!!); result.success(null) }
            "cancel" -> { Notifications.cancel(app, call.argument<String>("room")!!); result.success(null) }
            "notifyNetwork" -> {
                Notifications.network(app, call.argument<String>("id")!!, call.argument<String>("title")!!, call.argument<String>("text")!!)
                result.success(null)
            }
            "cancelNetwork" -> { Notifications.cancelNetwork(app, call.argument<String>("id")!!); result.success(null) }
            "metered" -> result.success(app.getSystemService(ConnectivityManager::class.java).isActiveNetworkMetered)
            "syncContacts" -> work(result) { Contacts.sync(app, call.argument<List<Map<String, String?>>>("contacts")!!) }
            "removeContacts" -> work(result) { Contacts.remove(app) }
            "call" -> work(result) {
                Contacts.call(app, activity, call.argument<String>("network")!!, call.argument<String>("phone")!!,
                    call.argument<Boolean>("video") == true)
            }
            "launchApp" -> result.success(Contacts.launch(app, activity, call.argument<String>("network")!!))
            "webLogin" -> {
                val a = activity ?: return result.success(null)
                if (pending != null) return result.success(null)
                pending = result
                @Suppress("DEPRECATION")
                a.startActivityForResult(Intent(a, WebLoginActivity::class.java)
                    .putExtra("params", JSONObject(call.arguments as Map<*, *>).toString()), WEB_LOGIN)
            }
            else -> result.notImplemented()
        }
    }

    private fun batteryExempt() =
        app.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(app.packageName)

    private fun work(result: MethodChannel.Result, action: () -> Any?) = thread {
        val r = runCatching(action)
        main.post {
            r.onSuccess { result.success(if (it is Unit) null else it) }
                .onFailure { result.error("fehler", it.javaClass.simpleName, null) }
        }
    }

    private fun ask(result: MethodChannel.Result, code: Int, vararg permissions: String) {
        val a = activity
        if (granted(permissions)) return result.success(true)
        if (a == null || pending != null) return result.success(false)
        pending = result
        asked = permissions
        a.requestPermissions(permissions, code)
    }

    /** Beim genauen Standort darf man in Android auch nur den ungefähren erlauben. Der reicht. */
    private fun askLocation(result: MethodChannel.Result) {
        val enough = arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION)
        val a = activity
        if (granted(enough)) return result.success(true)
        if (a == null || pending != null) return result.success(false)
        pending = result
        asked = enough
        a.requestPermissions(enough + Manifest.permission.ACCESS_FINE_LOCATION, ASK_LOCATION)
    }

    private var asked: Array<out String> = emptyArray()
    private fun granted(p: Array<out String>) = p.all { app.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    fun permissionResult(code: Int) {
        if (code !in ASK_NOTIFICATIONS..ASK_LOCATION) return
        pending?.success(granted(asked))
        pending = null
    }

    fun stickerFolderResult(folder: Uri?) {
        pending?.success(folder != null && runCatching { Stickers.keep(app, folder) }.isSuccess)
        pending = null
    }

    /** Ohne [target] wurde beim Speicherort abgebrochen. */
    fun saveFileResult(target: Uri?) {
        val call = unsaved ?: return
        val result = pending ?: return
        unsaved = null
        pending = null
        if (target == null) return result.success(null)
        work(result) { SavedFiles.write(app, target, call.argument<ByteArray>("bytes")!!, call.argument<Boolean>("keep") == true) }
    }

    fun webLoginResult(data: Intent?) {
        data?.getStringExtra("problem")?.let {
            pending?.error("webLogin", it, null)
            pending = null
            return
        }
        val json = data?.getStringExtra("values")?.let(::JSONObject)
        pending?.success(json?.keys()?.asSequence()?.associateWith { json.getString(it) })
        pending = null
    }
}
