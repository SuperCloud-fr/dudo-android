package com.dudo.dudo

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Reçoit les liens `dudo://join/CODE` (partage d'un salon) et les passe à
/// Flutter : soit au démarrage via `getInitialLink`, soit à chaud via `link`.
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingLink: String? = null
    private var consumedInitialLink = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialLink" -> {
                    result.success(pendingLink)
                    pendingLink = null
                }
                else -> result.notImplemented()
            }
        }

        // L'intent qui a lancé l'activité (démarrage à froid). On ne le
        // relit pas si l'activité est recréée : le lien a déjà été traité.
        if (!consumedInitialLink) {
            consumedInitialLink = true
            pendingLink = intent?.data?.toString()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        val link = intent.data?.toString() ?: return
        val current = channel
        if (current != null) {
            current.invokeMethod("link", link)
        } else {
            pendingLink = link
        }
    }

    companion object {
        private const val CHANNEL = "dudo/links"
    }
}
