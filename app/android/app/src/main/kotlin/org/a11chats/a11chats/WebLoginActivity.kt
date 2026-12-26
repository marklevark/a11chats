package org.a11chats.a11chats

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.os.Bundle
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebStorage
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONObject

/**
 * Zeigt die Anmeldeseite des Netzwerks und übernimmt danach die Sitzung, wie
 * sie die Bridge vorgibt. Das Passwort sieht nur die Seite selbst.
 */
class WebLoginActivity : Activity() {
    private class Field(val id: String, val required: Boolean, val kind: String, val name: String, val domain: String, val url: Regex?)

    private lateinit var web: WebView
    private lateinit var address: TextView
    private lateinit var fields: List<Field>
    private var waitFor: Regex? = null
    private val headers = java.util.concurrent.ConcurrentHashMap<String, String>()
    private var done = false

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val p = JSONObject(intent.getStringExtra("params") ?: return finish())
        val list = p.getJSONArray("fields")
        fields = (0 until list.length()).mapNotNull { i ->
            val f = list.getJSONObject(i)
            val s = f.optJSONArray("sources")?.optJSONObject(0) ?: return@mapNotNull null
            Field(f.getString("id"), f.optBoolean("required"), s.optString("type"), s.optString("name"), s.optString("cookie_domain"),
                s.optString("request_url_regex").takeIf { it.isNotEmpty() }?.let(::Regex))
        }
        waitFor = p.optString("wait_for_url_pattern").takeIf { it.isNotEmpty() }?.let(::Regex)

        address = TextView(this).apply { setPadding(32, 24, 32, 24); textSize = 14f; maxLines = 1 }
        web = WebView(this)
        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            fitsSystemWindows = true
            addView(address)
            addView(web, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        })
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        CookieManager.getInstance().setAcceptThirdPartyCookies(web, true)
        web.webViewClient = object : WebViewClient() {
            override fun onPageStarted(view: WebView, url: String, icon: Bitmap?) {
                address.text = android.net.Uri.parse(url).host
            }

            override fun onPageFinished(view: WebView, url: String) = check()
            override fun doUpdateVisitedHistory(view: WebView, url: String, reload: Boolean) = check()

            override fun shouldInterceptRequest(view: WebView, r: WebResourceRequest): WebResourceResponse? {
                for (f in fields) {
                    if (f.kind != "request_header" || f.url?.containsMatchIn(r.url.toString()) == false) continue
                    r.requestHeaders.entries.firstOrNull { it.key.equals(f.name, true) }?.let { headers[f.id] = it.value }
                }
                return null
            }
        }
        web.loadUrl(p.getString("url"))
    }

    private fun value(f: Field): String? = when {
        f.kind == "cookie" -> cookies(f.domain).firstNotNullOfOrNull { c ->
            c.split("; ").firstOrNull { it.substringBefore('=') == f.name }?.substringAfter('=')
        }
        f.name.equals("cookie", true) -> cookies("www.linkedin.com").firstOrNull()
        else -> headers[f.id]
    }

    private fun cookies(domain: String): List<String> {
        val host = domain.trimStart('.')
        return listOfNotNull("https://$host/", "https://www.$host/")
            .mapNotNull { CookieManager.getInstance().getCookie(it) }
    }

    private fun check() {
        if (done || waitFor?.containsMatchIn(web.url.orEmpty()) == false) return
        val values = JSONObject()
        for (f in fields) {
            val v = value(f)
            if (v == null && f.required) return
            if (v != null) values.put(f.id, v)
        }
        done = true
        setResult(RESULT_OK, Intent().putExtra("values", values.toString()))
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        @Suppress("DEPRECATION")
        if (web.canGoBack()) web.goBack() else super.onBackPressed()
    }

    override fun onDestroy() {
        // Die Sitzung gehört ab jetzt der Bridge, im Gerät bleibt nichts davon zurück.
        CookieManager.getInstance().removeAllCookies(null)
        WebStorage.getInstance().deleteAllData()
        if (::web.isInitialized) web.destroy()
        super.onDestroy()
    }
}
