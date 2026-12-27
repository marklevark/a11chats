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

/** Legt einen Chat auf den Startbildschirm. */
object Shortcuts {
    fun pin(c: Context, room: String, name: String, picture: ByteArray?): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        val m = c.getSystemService(ShortcutManager::class.java)
        if (!m.isRequestPinShortcutSupported) return false
        val open = Intent(c, MainActivity::class.java).setAction(Intent.ACTION_VIEW)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP).putExtra("room", room)
        return m.requestPinShortcut(ShortcutInfo.Builder(c, room).setShortLabel(name.ifBlank { "Chat" })
            .setIcon(Icon.createWithBitmap(round(name, picture))).setIntent(open).build(), null)
    }

    private fun round(name: String, picture: ByteArray?): Bitmap {
        val size = 192
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val canvas = Canvas(out)
        val image = picture?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        if (image != null) {
            val scale = size.toFloat() / minOf(image.width, image.height)
            paint.shader = BitmapShader(image, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply {
                    setScale(scale, scale)
                    postTranslate((size - image.width * scale) / 2, (size - image.height * scale) / 2)
                })
            }
        } else {
            paint.color = Color.rgb(0, 128, 105)
        }
        canvas.drawCircle(size / 2f, size / 2f, size / 2f, paint)
        if (image == null) {
            val text = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textSize = 92f; textAlign = Paint.Align.CENTER }
            val letter = name.firstOrNull(Char::isLetterOrDigit)?.uppercase() ?: "#"
            canvas.drawText(letter, size / 2f, size / 2f - (text.ascent() + text.descent()) / 2, text)
        }
        return out
    }
}
