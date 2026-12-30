package org.a11chats.a11chats

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document

/**
 * Liest die Sticker, die WhatsApp auf dem Gerät ablegt. Den Ordner gibt der Nutzer
 * selbst frei, eine Berechtigung für den ganzen Speicher braucht es dafür nicht.
 */
object Stickers {
    private const val STORAGE = "com.android.externalstorage.documents"
    private const val WHATSAPP = "primary:Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Stickers"
    private const val MAX_SIZE = 4L * 1024 * 1024

    /** Weg zu den Stickern, falls ein Ordner weiter oben gewählt wurde. */
    private val steps = listOf("com.whatsapp", "WhatsApp", "Media", "WhatsApp Stickers")

    private class Entry(val id: String, val name: String, val folder: Boolean, val size: Long, val changed: Long)

    /** Die Ordnerauswahl von Android, gleich an der richtigen Stelle geöffnet. */
    fun choose(): Intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        .putExtra(DocumentsContract.EXTRA_INITIAL_URI, DocumentsContract.buildDocumentUri(STORAGE, WHATSAPP))

    /** Merkt sich die Freigabe und gibt eine frühere zurück. */
    fun keep(c: Context, folder: Uri) {
        val read = Intent.FLAG_GRANT_READ_URI_PERMISSION
        c.contentResolver.takePersistableUriPermission(folder, read)
        for (old in c.contentResolver.persistedUriPermissions) {
            // Einzelne Dateien gehören zu SavedFiles.
            if (old.uri != folder && DocumentsContract.isTreeUri(old.uri)) c.contentResolver.releasePersistableUriPermission(old.uri, read)
        }
    }

    /** Alle Sticker, der neueste zuerst. Null, solange kein Ordner freigegeben ist. */
    fun list(c: Context): List<Map<String, String>>? {
        val tree = c.contentResolver.persistedUriPermissions
            .firstOrNull { it.isReadPermission && DocumentsContract.isTreeUri(it.uri) }?.uri ?: return null
        var found = entries(c, tree, DocumentsContract.getTreeDocumentId(tree))
        for (step in steps) {
            val next = found.firstOrNull { it.folder && it.name == step } ?: continue
            found = entries(c, tree, next.id)
        }
        return found.filter { !it.folder && it.name.endsWith(".webp", ignoreCase = true) && it.size in 1..MAX_SIZE }
            .sortedByDescending { it.changed }
            .map { mapOf("uri" to DocumentsContract.buildDocumentUriUsingTree(tree, it.id).toString(), "name" to it.name) }
    }

    /** Ein gelöschter Ordner zählt als leer. */
    private fun entries(c: Context, tree: Uri, folder: String): List<Entry> = runCatching {
        c.contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, folder),
            arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
                Document.COLUMN_SIZE, Document.COLUMN_LAST_MODIFIED), null, null, null)?.use {
            buildList {
                while (it.moveToNext()) {
                    add(Entry(it.getString(0), it.getString(1).orEmpty(), it.getString(2) == Document.MIME_TYPE_DIR,
                        it.getLong(3), it.getLong(4)))
                }
            }
        }
    }.getOrNull().orEmpty()

    fun read(c: Context, sticker: Uri): ByteArray = c.contentResolver.openInputStream(sticker)!!.use { it.readBytes() }
}
