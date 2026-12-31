package org.a11chats.a11chats

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import io.flutter.plugin.common.MethodCall

object Notifications {
    const val CONNECTION_ID = 1
    private const val UNKNOWN_ID = 3
    private const val NETWORK_ID = 4
    private const val CALL_ID = 5

    /** Steht anstelle eines Chats im Intent und öffnet die Seite „Netzwerke“. */
    private const val NETWORKS = "a11:networks"
    private const val MESSAGES = "nachrichten"
    private const val CONNECTION = "verbindung"
    private const val CALLS = "anrufe"

    private class Line(val sender: String, val text: String, val time: Long, val picture: Icon?)
    private val open = mutableMapOf<String, MutableList<Line>>()

    private fun manager(c: Context): NotificationManager = c.getSystemService(NotificationManager::class.java).also {
        it.createNotificationChannel(NotificationChannel(MESSAGES, c.getString(R.string.channel_messages), NotificationManager.IMPORTANCE_HIGH))
        // Lautlos und ohne Einblendung: Die Original-App klingelt selbst, und ihre Knöpfe sollen frei bleiben.
        it.createNotificationChannel(
            NotificationChannel(CALLS, c.getString(R.string.channel_calls), NotificationManager.IMPORTANCE_DEFAULT).apply {
                setSound(null, null)
                enableVibration(false)
            })
        it.createNotificationChannel(
            NotificationChannel(CONNECTION, c.getString(R.string.channel_connection), NotificationManager.IMPORTANCE_MIN).apply { setShowBadge(false) })
    }

    fun allowed(c: Context) = manager(c).areNotificationsEnabled()

    private fun openIntent(c: Context, room: String?) = PendingIntent.getActivity(c, room.hashCode(),
        Intent(c, MainActivity::class.java).putExtra("room", room).setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun connection(c: Context): Notification {
        manager(c)
        return Notification.Builder(c, CONNECTION).setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(c.getString(R.string.connected)).setContentIntent(openIntent(c, null)).setOngoing(true).build()
    }

    private fun action(c: Context, room: String, name: String, mutable: Boolean) = PendingIntent.getBroadcast(c, 0,
        Intent(c, NotificationReceiver::class.java).setAction(name).setData(Uri.fromParts("a11chats", room, null)),
        PendingIntent.FLAG_UPDATE_CURRENT or
            (if (mutable && Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else if (mutable) 0 else PendingIntent.FLAG_IMMUTABLE))

    fun show(c: Context, call: MethodCall) {
        val room = call.argument<String>("room")!!
        val lines = open.getOrPut(room) { shownLines(c, room) }
        lines += Line(call.argument<String>("sender")!!, call.argument<String>("text")!!, call.argument<Number>("time")!!.toLong(),
            call.argument<ByteArray>("picture")?.let(::round))
        while (lines.size > 8) lines.removeAt(0)
        post(c, room, call.argument<String>("title")!!, call.argument<Boolean>("group") == true, call.argument<String>("account"), lines)
    }

    /** Chats, die gerade eine Benachrichtigung haben. */
    fun rooms(c: Context) = manager(c).activeNotifications.filter { it.id == 2 || it.id == CALL_ID }.mapNotNull { it.tag }.distinct()

    /** Wurde die App inzwischen beendet, stehen die bisherigen Zeilen nur noch in der Benachrichtigung. */
    private fun shownLines(c: Context, room: String): MutableList<Line> {
        if (Build.VERSION.SDK_INT < 28) return mutableListOf()
        val old = manager(c).activeNotifications.firstOrNull { it.id == 2 && it.tag == room }?.notification
        @Suppress("DEPRECATION")
        val messages = old?.extras?.getParcelableArray(Notification.EXTRA_MESSAGES) ?: return mutableListOf()
        return Notification.MessagingStyle.Message.getMessagesFromBundleArray(messages)
            .map { Line(it.senderPerson?.name?.toString().orEmpty(), it.text?.toString().orEmpty(), it.timestamp, it.senderPerson?.icon) }.toMutableList()
    }

    /** Es ist etwas da, aber der Server war nicht erreichbar. Besser so als gar kein Hinweis. */
    fun unknown(c: Context) = manager(c).notify(UNKNOWN_ID, Notification.Builder(c, MESSAGES).setSmallIcon(R.drawable.ic_notification)
        .setContentTitle("A11Chats").setContentText(c.getString(R.string.new_message))
        .setContentIntent(openIntent(c, null)).setAutoCancel(true).build())

    fun cancelUnknown(c: Context) = manager(c).cancel(UNKNOWN_ID)

    /** Ein Netzwerk ist nicht mehr verbunden. Je Konto gibt es höchstens eine Meldung. */
    fun network(c: Context, id: String, title: String, text: String) = manager(c).notify(id, NETWORK_ID,
        Notification.Builder(c, MESSAGES).setSmallIcon(R.drawable.ic_notification).setContentTitle(title).setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text)).setCategory(Notification.CATEGORY_ERROR)
            .setContentIntent(openIntent(c, NETWORKS)).setAutoCancel(true).build())

    fun cancelNetwork(c: Context, id: String) = manager(c).cancel(id, NETWORK_ID)

    /** [account] ist das eigene Konto, wenn es im selben Netzwerk mehrere gibt. */
    private fun post(c: Context, room: String, title: String, group: Boolean, account: String?, lines: List<Line>) {
        val icon = Icon.createWithResource(c, R.drawable.ic_notification)
        val style = Notification.MessagingStyle(Person.Builder().setName(c.getString(R.string.you)).build()).setGroupConversation(group)
        if (group) style.setConversationTitle(title)
        for (l in lines) {
            // Kam das Bild erst bei einer späteren Nachricht an, gilt es im Direktchat auch für die früheren.
            val picture = l.picture ?: if (group) null else lines.lastOrNull { it.sender == l.sender && it.picture != null }?.picture
            style.addMessage(l.text, l.time, Person.Builder().setName(l.sender).setIcon(picture).build())
        }
        // Auf dem Sperrbildschirm steht nur, dass etwas da ist, wenn der Inhalt verborgen sein soll.
        val public = Notification.Builder(c, MESSAGES).setSmallIcon(icon).setContentTitle("A11Chats").setContentText(c.getString(R.string.new_message)).build()
        manager(c).notify(room, 2, Notification.Builder(c, MESSAGES).setSmallIcon(icon).setStyle(style).setSubText(account)
            .setCategory(Notification.CATEGORY_MESSAGE).setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(public)
            .setContentIntent(openIntent(c, room)).setAutoCancel(true).setShowWhen(true).setWhen(lines.last().time)
            .addAction(reply(c, room)).addAction(read(c, room)).build())
    }

    private fun reply(c: Context, room: String) =
        Notification.Action.Builder(Icon.createWithResource(c, R.drawable.ic_notification), c.getString(R.string.reply), action(c, room, "reply", true))
            .addRemoteInput(RemoteInput.Builder("text").setLabel(c.getString(R.string.message)).build())
            .setSemanticAction(Notification.Action.SEMANTIC_ACTION_REPLY).build()

    private fun read(c: Context, room: String) =
        Notification.Action.Builder(Icon.createWithResource(c, R.drawable.ic_notification), c.getString(R.string.mark_read), action(c, room, "read", false))
            .setSemanticAction(Notification.Action.SEMANTIC_ACTION_MARK_AS_READ).build()

    /**
     * Ein Anruf in einem Netzwerk. Annehmen lässt er sich nur in der Original-App, die auch selbst klingelt.
     * Deshalb ist es eine gewöhnliche Meldung. Der eigene Kanal ist lautlos, einen Ton kann man in Android dazu wählen.
     */
    fun call(c: Context, call: MethodCall) {
        val room = call.argument<String>("room")!!
        val icon = Icon.createWithResource(c, R.drawable.ic_notification)
        val public = Notification.Builder(c, CALLS).setSmallIcon(icon).setContentTitle("A11Chats").setContentText(c.getString(R.string.new_call)).build()
        val b = Notification.Builder(c, CALLS).setSmallIcon(icon).setContentTitle(call.argument<String>("title"))
            .setContentText(call.argument<String>("text")).setSubText(call.argument<String>("about"))
            .setLargeIcon(call.argument<ByteArray>("picture")?.let(::round))
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(public)
            .setContentIntent(openIntent(c, room)).setAutoCancel(true).setShowWhen(true).setWhen(call.argument<Number>("time")!!.toLong())
        call.argument<String>("network")?.let { Contacts.launcher(c, it) }?.let {
            val open = PendingIntent.getActivity(c, 0, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            b.addAction(Notification.Action.Builder(icon, call.argument<String>("open"), open).build())
        }
        manager(c).notify(room, CALL_ID, b.addAction(reply(c, room)).addAction(read(c, room)).build())
    }

    fun cancelCall(c: Context, room: String) = manager(c).cancel(room, CALL_ID)

    /** Nicht jede Android-Version schneidet das Profilbild selbst rund zu. */
    private fun round(bytes: ByteArray): Icon? {
        val image = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        val size = 128
        val scale = size / minOf(image.width, image.height).toFloat()
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        paint.shader = BitmapShader(image, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
            setLocalMatrix(Matrix().apply {
                setScale(scale, scale)
                postTranslate((size - image.width * scale) / 2, (size - image.height * scale) / 2)
            })
        }
        Canvas(out).drawCircle(size / 2f, size / 2f, size / 2f, paint)
        return Icon.createWithBitmap(out)
    }

    fun cancel(c: Context, room: String) {
        open.remove(room)
        manager(c).cancel(room, 2)
        cancelCall(c, room)
    }

    fun clear(c: Context) {
        for (room in open.keys + rooms(c)) cancel(c, room)
        for (n in manager(c).activeNotifications.filter { it.id == NETWORK_ID }) n.tag?.let { cancelNetwork(c, it) }
        cancelUnknown(c)
    }
}

class NotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val room = intent.data?.schemeSpecificPart ?: return
        val text = RemoteInput.getResultsFromIntent(intent)?.getCharSequence("text")?.toString()
        if (intent.action == "reply" && text.isNullOrBlank()) return
        val wait = goAsync()
        Bridge.work(context.applicationContext, intent.action!!, mapOf("room" to room, "text" to text), wait)
        Notifications.cancel(context, room)
    }
}
