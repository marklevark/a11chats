package org.a11chats.a11chats

import android.app.Activity
import android.content.ClipData
import android.content.ComponentName
import android.content.ContentProvider
import android.content.ContentValues
import android.content.Intent
import android.database.MatrixCursor
import android.net.Uri
import android.os.Handler
import android.os.HandlerThread
import android.os.ParcelFileDescriptor
import android.os.ProxyFileDescriptorCallback
import android.os.storage.StorageManager
import android.provider.OpenableColumns
import java.io.FileNotFoundException
import java.util.UUID

/**
 * Gibt eine Datei an andere Apps weiter. Sie bleibt dabei im Arbeitsspeicher,
 * damit nichts unverschlüsselt auf dem Gerät liegen bleibt. Lesen darf nur die
 * App, die im Teilen-Menü gewählt wurde.
 */
class ShareProvider : ContentProvider() {
    private class Item(val id: String, val name: String, val mime: String, val bytes: ByteArray)

    companion object {
        @Volatile private var item: Item? = null
        private val worker by lazy { Handler(HandlerThread("teilen").apply { start() }.looper) }

        fun share(a: Activity, name: String, mime: String, bytes: ByteArray) {
            val i = Item(UUID.randomUUID().toString(), name, mime, bytes)
            item = i
            val uri = Uri.parse("content://${a.packageName}.share/${i.id}")
            val send = Intent(Intent.ACTION_SEND).setType(mime).putExtra(Intent.EXTRA_STREAM, uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            send.clipData = ClipData.newRawUri(null, uri)
            // Innerhalb der App gibt es dafür „Weiterleiten“.
            a.startActivity(Intent.createChooser(send, null)
                .putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, arrayOf(ComponentName(a, ShareActivity::class.java))))
        }
    }

    private fun find(uri: Uri) = item?.takeIf { it.id == uri.lastPathSegment }

    override fun onCreate() = true
    override fun getType(uri: Uri) = find(uri)?.mime

    override fun query(uri: Uri, columns: Array<out String>?, s: String?, args: Array<out String>?, order: String?): MatrixCursor? {
        val i = find(uri) ?: return null
        val names = columns ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        return MatrixCursor(names).apply {
            addRow(names.map {
                when (it) {
                    OpenableColumns.DISPLAY_NAME -> i.name
                    OpenableColumns.SIZE -> i.bytes.size
                    else -> null
                }
            })
        }
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        val bytes = find(uri)?.bytes
        if (bytes == null || mode != "r") throw FileNotFoundException()
        return context!!.getSystemService(StorageManager::class.java).openProxyFileDescriptor(
            ParcelFileDescriptor.MODE_READ_ONLY,
            object : ProxyFileDescriptorCallback() {
                override fun onGetSize() = bytes.size.toLong()
                override fun onRead(offset: Long, size: Int, data: ByteArray): Int {
                    if (offset >= bytes.size) return 0
                    val n = minOf(size, bytes.size - offset.toInt())
                    bytes.copyInto(data, 0, offset.toInt(), offset.toInt() + n)
                    return n
                }
                override fun onRelease() = Unit
            }, worker)
    }

    override fun insert(uri: Uri, values: ContentValues?) = null
    override fun update(uri: Uri, values: ContentValues?, s: String?, args: Array<out String>?) = 0
    override fun delete(uri: Uri, s: String?, args: Array<out String>?) = 0
}
