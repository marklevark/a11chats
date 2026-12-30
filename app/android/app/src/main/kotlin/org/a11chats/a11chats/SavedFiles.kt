package org.a11chats.a11chats

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.webkit.MimeTypeMap
import java.io.FileOutputStream
import java.io.OutputStream

/**
 * Speichert Dateien aus Chats dort, wo der Nutzer es will, und öffnet sie später wieder.
 * Selbst verschickte öffnet sie am alten Ort, solange Android das erlaubt.
 * Dafür merkt sich Android je Datei eine Freigabe, eine Berechtigung für den Speicher braucht es nicht.
 */
object SavedFiles {
    /** Android hebt nur begrenzt viele Freigaben auf und würde sonst auch die für die Sticker verwerfen. */
    private const val MOST = 100

    /** Die Auswahl des Speicherorts. */
    fun choose(name: String, mime: String): Intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
        .addCategory(Intent.CATEGORY_OPENABLE)
        .putExtra(Intent.EXTRA_TITLE, name)
        .setType(typeOf(name, mime))

    /** Passt die Art nicht zur Endung, hängt Android eine zweite an. Bei einer unbekannten Endung bleibt sie deshalb offen. */
    private fun typeOf(name: String, mime: String): String {
        val ending = name.substringAfterLast('.', "").lowercase()
        if (ending.isEmpty()) return mime
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(ending) ?: "*/*"
    }

    /** Schreibt die Datei und liefert ihre Adresse. Mit [keep] lässt sie sich auch nach einem Neustart noch öffnen. */
    fun write(c: Context, target: Uri, bytes: ByteArray, keep: Boolean): String {
        output(c, target).use { it.write(bytes) }
        if (keep) SavedFiles.keep(c, target)
        return target.toString()
    }

    /** Ersetzt den ganzen Inhalt. Nicht jeder Speicherort kennt „wt“, und „w“ allein ließe das Ende einer längeren Datei stehen. */
    private fun output(c: Context, target: Uri): OutputStream {
        runCatching { c.contentResolver.openOutputStream(target, "wt") }.getOrNull()?.let { return it }
        val out = c.contentResolver.openOutputStream(target, "w")!!
        runCatching { (out as? FileOutputStream)?.channel?.truncate(0) }
        return out
    }

    /** Hebt den Zugriff über einen Neustart hinaus auf. False, wenn die App, aus der die Datei kommt, das nicht zulässt. */
    fun keep(c: Context, file: Uri): Boolean = runCatching {
        val read = Intent.FLAG_GRANT_READ_URI_PERMISSION
        c.contentResolver.takePersistableUriPermission(file, read)
        c.contentResolver.persistedUriPermissions
            .filter { !DocumentsContract.isTreeUri(it.uri) }
            .sortedByDescending { it.persistedTime }
            .drop(MOST)
            .forEach { c.contentResolver.releasePersistableUriPermission(it.uri, read) }
    }.isSuccess

    /** False, wenn sie gelöscht oder verschoben wurde oder die Freigabe fehlt. */
    fun exists(c: Context, file: Uri): Boolean = runCatching {
        c.contentResolver.query(file, arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID), null, null, null)
            ?.use { it.moveToFirst() }
    }.getOrNull() ?: false

    /** Öffnet sie in der passenden App: opened, gone oder noApp. */
    fun open(a: Activity, file: Uri, mime: String): String {
        if (!exists(a, file)) return "gone"
        val known = runCatching { a.contentResolver.getType(file) }.getOrNull()
            ?.takeIf { it != "application/octet-stream" && it != "*/*" }
        return try {
            a.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(file, known ?: mime)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
            "opened"
        } catch (_: ActivityNotFoundException) {
            "noApp"
        } catch (_: SecurityException) {
            "gone"
        }
    }
}
