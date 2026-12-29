package org.a11chats.a11chats

import android.app.Activity
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Parcelable
import android.provider.OpenableColumns
import android.util.Size
import android.webkit.MimeTypeMap
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Ziel im Teilen-Menü anderer Apps. Zeigt selbst nichts und reicht alles an die
 * laufende App weiter. Direkt an MainActivity würde Android sie ein zweites Mal
 * öffnen, innerhalb der teilenden App.
 */
class ShareActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) Incoming.receive(this, intent)
        finish()
    }
}

/** Was eine andere App geteilt hat, bis die App es abholt. */
object Incoming {
    private class Share(val room: String?, val text: String?, val type: String?, val files: List<Uri>)

    @Volatile private var waiting: Share? = null

    fun receive(a: Activity, intent: Intent) {
        val share = runCatching { read(a, intent) }.getOrNull() ?: return
        val open = Intent(a, MainActivity::class.java).setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        waiting = share
        // Das Leserecht gilt nur, solange die Activity lebt, die es bekommen hat. MainActivity bekommt daher ein eigenes.
        val granting = Intent(open).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        for (uri in share.files) granting.clipData?.addItem(ClipData.Item(uri)) ?: run { granting.clipData = ClipData.newRawUri(null, uri) }
        runCatching { a.startActivity(granting) }.onFailure { a.startActivity(open) }
        Bridge.shared()
    }

    @Suppress("DEPRECATION")
    private fun read(c: Context, i: Intent): Share {
        val streams = if (i.action == Intent.ACTION_SEND_MULTIPLE) i.getParcelableArrayListExtra<Parcelable>(Intent.EXTRA_STREAM).orEmpty()
            else listOfNotNull(i.getParcelableExtra<Parcelable>(Intent.EXTRA_STREAM))
        val text = listOf(Intent.EXTRA_TEXT, Intent.EXTRA_SUBJECT).firstNotNullOfOrNull { key ->
            i.getCharSequenceExtra(key)?.toString()?.takeIf(String::isNotBlank)
        }
        // Eine fremde App darf uns keine eigenen Dateien unterschieben.
        val files = streams.filterIsInstance<Uri>().filter {
            it.scheme == "content" && it.authority?.substringAfterLast('@')?.startsWith(c.packageName) == false
        }
        return Share(i.getStringExtra(Intent.EXTRA_SHORTCUT_ID), text, i.type, files)
    }

    fun take(c: Context): Map<String, Any?>? {
        val s = waiting ?: return null
        waiting = null
        return mapOf("room" to s.room, "text" to s.text, "files" to s.files.map { describe(c, it, s.type) })
    }

    private fun describe(c: Context, uri: Uri, type: String?): Map<String, String?> {
        val types = MimeTypeMap.getSingleton()
        val name = runCatching {
            c.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0) else null }
        }.getOrNull()?.takeIf(String::isNotBlank) ?: uri.lastPathSegment?.substringAfterLast('/') ?: "file"
        val mime = listOf(runCatching { c.contentResolver.getType(uri) }.getOrNull(), type).firstOrNull { it != null && '*' !in it }
            ?: types.getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase())
        val ending = if ('.' in name) null else types.getExtensionFromMimeType(mime)
        return mapOf("uri" to uri.toString(), "name" to if (ending == null) name else "$name.$ending", "mime" to mime)
    }

    private fun folder(c: Context) = File(c.cacheDir, "shared")

    /** Entfernt Zwischendateien, die nach einem Absturz liegen geblieben sind. */
    fun clean(c: Context) {
        folder(c).deleteRecursively()
    }

    /** Kopiert eine geteilte Datei in eine Zwischendatei. Liefert null, wenn sie größer als [limit] ist. */
    fun copy(c: Context, uri: Uri, limit: Long): String? {
        val file = File.createTempFile("teilen", null, folder(c).apply { mkdirs() })
        var size = 0L
        try {
            c.contentResolver.openInputStream(uri)!!.use { from ->
                file.outputStream().use { to ->
                    val part = ByteArray(1 shl 16)
                    while (size <= limit) {
                        val n = from.read(part)
                        if (n < 0) return file.path
                        to.write(part, 0, n)
                        size += n
                    }
                }
            }
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        file.delete()
        return null
    }

    /** Kleines Vorschaubild für Fotos und Videos, sonst null. */
    fun thumbnail(c: Context, uri: Uri): ByteArray? {
        if (Build.VERSION.SDK_INT < 29) return null
        val image = runCatching { c.contentResolver.loadThumbnail(uri, Size(720, 720), null) }.getOrNull() ?: return null
        return ByteArrayOutputStream().also {
            image.compress(if (image.hasAlpha()) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG, 85, it)
        }.toByteArray()
    }

    /** Erstes Bild eines gerade aufgenommenen Videos, höchstens 720 Bildpunkte lang. */
    fun frame(path: String): ByteArray? {
        val video = MediaMetadataRetriever()
        try {
            video.setDataSource(path)
            val full = video.getFrameAtTime(0) ?: return null
            val scale = minOf(1f, 720f / maxOf(full.width, full.height))
            val image = Bitmap.createScaledBitmap(full, (full.width * scale).toInt(), (full.height * scale).toInt(), true)
            return ByteArrayOutputStream().also { image.compress(Bitmap.CompressFormat.JPEG, 80, it) }.toByteArray()
        } finally {
            video.release()
        }
    }
}
