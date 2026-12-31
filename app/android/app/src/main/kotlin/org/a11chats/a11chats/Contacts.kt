package org.a11chats.a11chats

import android.accounts.AbstractAccountAuthenticator
import android.accounts.Account
import android.accounts.AccountAuthenticatorResponse
import android.accounts.AccountManager
import android.app.Activity
import android.app.Service
import android.content.ContentProviderOperation
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.ContactsContract
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsContract.CommonDataKinds.StructuredName
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.RawContacts

/**
 * Überträgt Chat-Kontakte in ein eigenes Konto des Telefonbuchs. Vorhandene
 * Kontakte werden nur gelesen, nie verändert.
 */
object Contacts {
    private const val TYPE = "org.a11chats.a11chats"
    private const val CHAT = "vnd.android.cursor.item/vnd.org.a11chats.chat"
    private val account = Account("A11Chats", TYPE)

    private fun own(uri: Uri): Uri = uri.buildUpon()
        .appendQueryParameter(ContactsContract.CALLER_IS_SYNCADAPTER, "true")
        .appendQueryParameter(RawContacts.ACCOUNT_NAME, account.name)
        .appendQueryParameter(RawContacts.ACCOUNT_TYPE, TYPE).build()

    fun sync(c: Context, contacts: List<Map<String, String?>>): Int {
        val accounts = AccountManager.get(c)
        // Konten unter einem früheren Namen der App entfernen
        accounts.getAccountsByType(TYPE).filter { it != account }.forEach { accounts.removeAccountExplicitly(it) }
        accounts.addAccountExplicitly(account, null, null)
        ContentResolver.setIsSyncable(account, ContactsContract.AUTHORITY, 0)
        c.contentResolver.insert(own(ContactsContract.Settings.CONTENT_URI), android.content.ContentValues().apply {
            put(ContactsContract.Settings.ACCOUNT_NAME, account.name)
            put(ContactsContract.Settings.ACCOUNT_TYPE, TYPE)
            put(ContactsContract.Settings.UNGROUPED_VISIBLE, 1)
        })
        // Eine Person mit mehreren Chats wird ein Eintrag, auch mit mehreren Nummern.
        val people = contacts.groupBy { it["person"] }.values
        fun phones(person: List<Map<String, String?>>) = person.mapNotNull { it["phone"] }.distinct()
        // Der eigene Bereich wird jedes Mal neu aufgebaut, so verschwinden auch alte Einträge.
        deleteOwn(c)
        // Vor dem Eintragen nachsehen, danach stünden dort auch die eigenen Einträge.
        val saved = people.associate { p -> p[0]["person"] to phones(p).firstNotNullOfOrNull { savedName(c, it) } }
        for (block in people.chunked(50)) {
            val ops = ArrayList<ContentProviderOperation>()
            for (person in block) {
                val row = ops.size
                ops += ContentProviderOperation.newInsert(own(RawContacts.CONTENT_URI))
                    .withValue(RawContacts.ACCOUNT_NAME, account.name).withValue(RawContacts.ACCOUNT_TYPE, TYPE).build()
                fun data(mime: String) = ContentProviderOperation.newInsert(own(Data.CONTENT_URI))
                    .withValueBackReference(Data.RAW_CONTACT_ID, row).withValue(Data.MIMETYPE, mime)
                val name = saved[person[0]["person"]] ?: person[0]["name"]
                ops += data(StructuredName.CONTENT_ITEM_TYPE).withValue(StructuredName.DISPLAY_NAME, name).build()
                for (phone in phones(person)) {
                    ops += data(Phone.CONTENT_ITEM_TYPE).withValue(Phone.NUMBER, phone).withValue(Phone.TYPE, Phone.TYPE_MOBILE).build()
                }
                for (chat in person) {
                    ops += data(CHAT).withValue(Data.DATA1, chat["room"]).withValue(Data.DATA2, "A11Chats")
                        .withValue(Data.DATA3, "${chat["network"]} in A11Chats").build()
                }
            }
            c.contentResolver.applyBatch(ContactsContract.AUTHORITY, ops)
        }
        return people.size
    }

    /**
     * Name, unter dem die Nummer sonst im Telefonbuch steht. Ohne ihn könnte Android den Namen aus
     * dem Netzwerk statt des selbst vergebenen anzeigen. Einträge ohne Namen zählen nicht.
     */
    private fun savedName(c: Context, phone: String): String? {
        val lookup = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(phone))
        val ids = c.contentResolver.query(lookup, arrayOf(ContactsContract.PhoneLookup.CONTACT_ID), null, null, null)
            ?.use { q -> generateSequence { if (q.moveToNext()) q.getLong(0) else null }.toList() }.orEmpty()
        return ids.distinct().firstNotNullOfOrNull { id ->
            c.contentResolver.query(ContactsContract.Contacts.CONTENT_URI, arrayOf(ContactsContract.Contacts.DISPLAY_NAME),
                "${ContactsContract.Contacts._ID} = ? AND ${ContactsContract.Contacts.DISPLAY_NAME_SOURCE} >= ?",
                arrayOf("$id", "${ContactsContract.DisplayNameSources.ORGANIZATION}"), null)
                ?.use { if (it.moveToFirst()) it.getString(0)?.takeIf(String::isNotBlank) else null }
        }
    }

    private fun deleteOwn(c: Context) =
        c.contentResolver.delete(own(RawContacts.CONTENT_URI), "${RawContacts.ACCOUNT_TYPE} = ?", arrayOf(TYPE))

    fun remove(c: Context) {
        deleteOwn(c)
        val accounts = AccountManager.get(c)
        accounts.getAccountsByType(TYPE).forEach { accounts.removeAccountExplicitly(it) }
    }

    /** Chat hinter einer angetippten Zeile im Telefonbuch. */
    fun roomOf(resolver: ContentResolver, uri: Uri): String? = runCatching {
        resolver.query(uri, arrayOf(Data.DATA1), "${Data.MIMETYPE} = ?", arrayOf(CHAT), null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
    }.getOrNull()

    /** Startet die Original-App. Fehlt, wenn sie nicht installiert ist. */
    fun launcher(c: Context, network: String): Intent? = when (network) {
        "whatsapp" -> "com.whatsapp"
        "signal" -> "org.thoughtcrime.securesms"
        "telegram" -> "org.telegram.messenger"
        "facebook" -> "com.facebook.orca"
        "discord" -> "com.discord"
        else -> null
    }?.let(c.packageManager::getLaunchIntentForPackage)

    /** Öffnet nur die Original-App, etwa für eine Gruppe, zu der es keinen Link gibt. */
    fun launch(c: Context, activity: Activity?, network: String): Boolean {
        val i = launcher(c, network) ?: return false
        return activity != null && runCatching { activity.startActivity(i) }.isSuccess
    }

    /**
     * Startet den Anruf in WhatsApp, Signal oder Telegram, sofern die Person dort im Telefonbuch steht.
     * Bei Telegram ist [phone] die Kennung des Kontos, so trägt Telegram seine Kontakte ein.
     */
    fun call(c: Context, activity: Activity?, network: String, phone: String, video: Boolean): Boolean {
        val a = activity ?: return false
        if (c.checkSelfPermission(android.Manifest.permission.READ_CONTACTS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return false
        val (pkg, mime) = when (network) {
            "whatsapp" -> "com.whatsapp" to "vnd.android.cursor.item/vnd.com.whatsapp.${if (video) "video" else "voip"}.call"
            "signal" -> "org.thoughtcrime.securesms" to
                "vnd.android.cursor.item/vnd.org.thoughtcrime.securesms.${if (video) "videocall" else "call"}"
            "telegram" -> "org.telegram.messenger" to
                "vnd.android.cursor.item/vnd.org.telegram.messenger.android.call${if (video) ".video" else ""}"
            else -> return false
        }
        fun start(row: String): Boolean {
            val uri = Uri.withAppendedPath(Data.CONTENT_URI, row)
            return runCatching { a.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime).setPackage(pkg)) }.isSuccess
        }
        if (network == "telegram") {
            val row = c.contentResolver.query(Data.CONTENT_URI, arrayOf(Data._ID), "${Data.MIMETYPE} = ? AND ${Data.DATA1} = ?",
                arrayOf(mime, phone), null)?.use { if (it.moveToFirst()) it.getString(0) else null }
            return row != null && start(row)
        }
        val lookup = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(phone))
        val ids = c.contentResolver.query(lookup, arrayOf(ContactsContract.PhoneLookup.CONTACT_ID), null, null, null)
            ?.use { q -> generateSequence { if (q.moveToNext()) q.getLong(0) else null }.toList() }.orEmpty()
        val digits = phone.filter(Char::isDigit)
        for (id in ids) {
            c.contentResolver.query(Data.CONTENT_URI, arrayOf(Data._ID, Data.DATA1), "${Data.CONTACT_ID} = ? AND ${Data.MIMETYPE} = ?",
                arrayOf("$id", mime), null)?.use { q ->
                while (q.moveToNext()) {
                    // Ein Kontakt kann mehrere Nummern haben, nur die richtige anrufen.
                    if (q.getString(1)?.filter(Char::isDigit)?.endsWith(digits.takeLast(9)) != true) continue
                    return start(q.getString(0))
                }
            }
        }
        return false
    }
}

/** Nur nötig, damit das Telefonbuch das Konto anzeigt. Eine Anmeldung gibt es hier nicht. */
class AccountService : Service() {
    override fun onBind(intent: Intent?) = object : AbstractAccountAuthenticator(this) {
        override fun editProperties(r: AccountAuthenticatorResponse?, t: String?) = null
        override fun addAccount(r: AccountAuthenticatorResponse?, t: String?, a: String?, f: Array<out String>?, o: Bundle?) = null
        override fun confirmCredentials(r: AccountAuthenticatorResponse?, a: Account?, o: Bundle?) = null
        override fun getAuthToken(r: AccountAuthenticatorResponse?, a: Account?, t: String?, o: Bundle?) = null
        override fun getAuthTokenLabel(t: String?) = null
        override fun updateCredentials(r: AccountAuthenticatorResponse?, a: Account?, t: String?, o: Bundle?) = null
        override fun hasFeatures(r: AccountAuthenticatorResponse?, a: Account?, f: Array<out String>?) = null
    }.iBinder
}
