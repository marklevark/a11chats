package org.a11chats.a11chats

import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.drawable.Icon
import android.os.Build

/** Einzelne Chats außerhalb der App: auf dem Startbildschirm und oben im Teilen-Menü. */
object Shortcuts {
    /** Verbindet die Chats mit dem Teilen-Ziel in res/xml/shortcuts.xml. */
    private const val CATEGORY = "org.a11chats.a11chats.CHAT"

    private fun manager(c: Context) = c.getSystemService(ShortcutManager::class.java)

    fun pin(c: Context, room: String, name: String, picture: ByteArray?): Boolean {
        val m = manager(c)
        return m.isRequestPinShortcutSupported && m.requestPinShortcut(info(c, room, name, picture, 0), null)
    }

    /** Ersetzt die Chats im Teilen-Menü, der wichtigste zuerst. */
    fun setTargets(c: Context, chats: List<Map<String, Any?>>): Boolean {
        val m = manager(c)
        return m.setDynamicShortcuts(chats.take(m.maxShortcutCountPerActivity).mapIndexed { i, chat ->
            info(c, chat["room"] as String, chat["name"] as String, chat["picture"] as ByteArray?, i)
        })
    }

    /** Android ordnet das Teilen-Menü auch danach, wie oft ein Chat benutzt wird. */
    fun used(c: Context, room: String) = manager(c).reportShortcutUsed(room)

    fun clear(c: Context) {
        val m = manager(c)
        val ids = m.dynamicShortcuts.map { it.id }
        m.removeAllDynamicShortcuts()
        if (Build.VERSION.SDK_INT >= 30) m.removeLongLivedShortcuts(ids)
    }

    private fun info(c: Context, room: String, name: String, picture: ByteArray?, rank: Int): ShortcutInfo {
        val open = Intent(c, MainActivity::class.java).setAction(Intent.ACTION_VIEW)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP).putExtra("room", room)
        return ShortcutInfo.Builder(c, room).setShortLabel(name.ifBlank { "Chat" })
            .setIcon(Icon.createWithAdaptiveBitmap(icon(name, picture))).setIntent(open)
            .setCategories(setOf(CATEGORY)).setRank(rank)
            .apply { if (Build.VERSION.SDK_INT >= 29) setLongLived(true) }.build()
    }

    /** Android schneidet das Symbol selbst zu, sicher sichtbar sind nur die mittleren zwei Drittel. */
    private fun icon(name: String, picture: ByteArray?): Bitmap {
        val size = 216
        val inner = size * 2 / 3f
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val image = picture?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        if (image != null) {
            val scale = inner / minOf(image.width, image.height)
            canvas.drawColor(Color.WHITE)
            canvas.drawPaint(Paint(Paint.FILTER_BITMAP_FLAG).apply {
                shader = BitmapShader(image, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                    setLocalMatrix(Matrix().apply {
                        setScale(scale, scale)
                        postTranslate((size - image.width * scale) / 2, (size - image.height * scale) / 2)
                    })
                }
            })
        } else {
            canvas.drawColor(Color.rgb(0, 102, 255))
            val text = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textSize = inner / 2; textAlign = Paint.Align.CENTER }
            val letter = name.firstOrNull(Char::isLetterOrDigit)?.uppercase() ?: "#"
            canvas.drawText(letter, size / 2f, size / 2f - (text.ascent() + text.descent()) / 2, text)
        }
        return out
    }
}
