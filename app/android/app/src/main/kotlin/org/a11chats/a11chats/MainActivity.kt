package org.a11chats.a11chats

import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    // Die App läuft in einer Engine, die der Hintergrunddienst am Leben hält.
    override fun provideFlutterEngine(context: Context): FlutterEngine = Bridge.engine(context)

    override fun shouldDestroyEngineWithHost() = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Bridge.activity = this
        Bridge.openFrom(intent, contentResolver)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        Bridge.openFrom(intent, contentResolver)
    }

    override fun onStart() {
        super.onStart()
        Notifications.cancelUnknown(this)
    }

    override fun onDestroy() {
        if (Bridge.activity === this) Bridge.activity = null
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        Bridge.permissionResult(code)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(code: Int, result: Int, data: Intent?) {
        super.onActivityResult(code, result, data)
        if (code == Bridge.WEB_LOGIN) Bridge.webLoginResult(data)
    }
}
