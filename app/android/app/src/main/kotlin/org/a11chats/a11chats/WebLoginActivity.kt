package org.a11chats.a11chats

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebStorage
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import org.json.JSONObject
import java.util.UUID

/**
 * Zeigt die Anmeldeseite des Netzwerks und übernimmt danach die Sitzung, wie
 * sie die Bridge vorgibt. Das Passwort sieht nur die Seite selbst. Manche
 * Schritte laufen ohne Zutun, dann steht statt der Seite ein Wartehinweis da.
 */
class WebLoginActivity : Activity() {
    private class Field(val id: String, val required: Boolean, val kind: String, val name: String, val domain: String, val url: Regex?)

    private lateinit var web: WebView
    private lateinit var fields: List<Field>
    private var waitFor: Regex? = null
    private val headers = java.util.concurrent.ConcurrentHashMap<String, String>()
    private val fromScript = HashMap<String, String>()
    private val clock = Handler(Looper.getMainLooper())
    private var done = false

    /** Ist die Seite fertig geladen? Vorher könnten noch Cookies fehlen. */
    private var loaded = false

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
        val hidden = p.optBoolean("hidden")

        val address = TextView(this).apply { setPadding(32, 24, 32, 24); textSize = 14f; maxLines = 1 }
        web = WebView(this)
        setContentView(FrameLayout(this).apply {
            fitsSystemWindows = true
            addView(LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                addView(address)
                addView(web, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
            })
            // Die Seite bleibt darunter in voller Größe, sonst bremst Android ihre Skripte.
            if (hidden) addView(waiting(), FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        })
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        // Manche Seiten bieten die Anmeldung nur einem Computer an.
        val hints = p.optJSONArray("user_agent_hints")?.let { h -> (0 until h.length()).map(h::optString) }.orEmpty()
        if ("desktop" in hints && "native" !in hints) web.settings.apply {
            userAgentString = userAgentString.replaceFirst(Regex("\\([^)]*\\)"), "(X11; Linux x86_64)")
                .replace(" Version/4.0", "").replace(" Mobile", "")
            useWideViewPort = true
            loadWithOverviewMode = true
            builtInZoomControls = true
            displayZoomControls = false
        }
        CookieManager.getInstance().setAcceptThirdPartyCookies(web, true)

        val init = p.optString("init_js")
        val extract = p.optString("extract_js").trim().trimEnd(';')
        // Das Kennwort kennt nur unser Skript. So kann keine Seite selbst Werte melden.
        val secret = UUID.randomUUID().toString()
        if (extract.isNotEmpty()) web.addJavascriptInterface(Receiver(secret), "a11chats")
        web.webViewClient = object : WebViewClient() {
            override fun onPageStarted(view: WebView, url: String, icon: Bitmap?) {
                loaded = false
                address.text = android.net.Uri.parse(url).host
                if (init.isNotEmpty()) view.evaluateJavascript(init, null)
            }

            override fun onPageFinished(view: WebView, url: String) {
                if (extract.isNotEmpty() && !done) view.evaluateJavascript(
                    """(async () => {
                        if (window.__a11chats) return
                        window.__a11chats = true
                        const r = await ($extract)
                        a11chats.found("$secret", JSON.stringify(r || {}))
                    })()""", null)
                loaded = true
                check()
            }

            override fun doUpdateVisitedHistory(view: WebView, url: String, reload: Boolean) = check()

            override fun shouldInterceptRequest(view: WebView, r: WebResourceRequest): WebResourceResponse? {
                for (f in fields) {
                    if (f.kind != "request_header" || f.url?.containsMatchIn(r.url.toString()) == false) continue
                    r.requestHeaders.entries.firstOrNull { it.key.equals(f.name, true) }?.let {
                        // Manche Seiten schicken den Wert erst, wenn sie schon fertig geladen sind.
                        if (headers.put(f.id, it.value) != it.value) clock.post { if (loaded) check() }
                    }
                }
                return null
            }
        }
        // Reste einer abgebrochenen Anmeldung würden die neue durcheinanderbringen.
        CookieManager.getInstance().removeAllCookies {
            if (isFinishing || isDestroyed) return@removeAllCookies
            setCookies(p)
            web.loadUrl(p.getString("url"))
        }
        if (hidden) clock.postDelayed({ if (!done) end(Intent().putExtra("problem", "timeout")) }, 60_000)
    }

    private inner class Receiver(private val secret: String) {
        @JavascriptInterface
        fun found(from: String, json: String) {
            if (from != secret) return
            val values = runCatching { JSONObject(json) }.getOrNull() ?: return
            clock.post {
                for (k in values.keys()) if (!values.isNull(k)) fromScript[k] = values.getString(k)
                check()
            }
        }
    }

    private fun waiting() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER
        isClickable = true
        val dark = resources.configuration.uiMode and 0x30 == 0x20
        setBackgroundColor(if (dark) Color.rgb(17, 20, 24) else Color.WHITE)
        addView(ProgressBar(context), LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT))
        addView(TextView(context).apply {
            text = getString(R.string.finishing_sign_in)
            textSize = 16f
            gravity = Gravity.CENTER
            setTextColor(if (dark) Color.WHITE else Color.BLACK)
            setPadding(48, 48, 48, 0)
        })
    }

    /** Setzt die Sitzung aus dem vorigen Schritt fort. */
    private fun setCookies(p: JSONObject) {
        val list = p.optJSONArray("initial_cookies") ?: return
        val jar = CookieManager.getInstance()
        for (i in 0 until list.length()) {
            val c = list.getJSONObject(i)
            val domain = c.getString("domain")
            jar.setCookie("https://${domain.trimStart('.')}/", buildString {
                append(c.getString("name")).append('=').append(c.getString("value"))
                append("; Path=").append(c.optString("path").ifEmpty { "/" })
                if (domain.startsWith('.')) append("; Domain=").append(domain)
                if (c.optBoolean("secure")) append("; Secure")
                if (c.optBoolean("http_only")) append("; HttpOnly")
            })
        }
        jar.flush()
    }

    private fun value(f: Field): String? = fromScript[f.id] ?: when {
        f.kind == "special" -> null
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
        end(Intent().putExtra("values", values.toString()))
    }

    private fun end(result: Intent) {
        done = true
        setResult(RESULT_OK, result)
        finish()
    }

    /**
     * Die Sitzung gehört ab jetzt der Bridge, im Gerät bleibt nichts davon zurück. Das passiert hier und
     * nicht erst in onDestroy: Das kommt oft so spät, dass es dem nächsten Schritt die Cookies nähme.
     */
    override fun finish() {
        if (::web.isInitialized) web.stopLoading()
        CookieManager.getInstance().removeAllCookies(null)
        WebStorage.getInstance().deleteAllData()
        super.finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        @Suppress("DEPRECATION")
        if (web.canGoBack()) web.goBack() else super.onBackPressed()
    }

    override fun onDestroy() {
        clock.removeCallbacksAndMessages(null)
        if (::web.isInitialized) web.destroy()
        super.onDestroy()
    }
}
