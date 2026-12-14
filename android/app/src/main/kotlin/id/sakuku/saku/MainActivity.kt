package id.sakuku.saku

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val settings = getSharedPreferences("settings", MODE_PRIVATE)
        val ledger = noBackupFilesDir.resolve("ledger.json")
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.sakuku.saku/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ledgerPath" -> result.success(ledger.absolutePath)
                    "readPreferences" -> {
                        // All pre-0.4 transactions are IDR, regardless of the saved language.
                        val currency = settings.getString("currency", null)
                            ?: if (ledger.exists()) "IDR" else null
                        result.success(mapOf(
                            "language" to settings.getString("language", "id"),
                            "currency" to currency,
                        ))
                    }
                    "savePreferences" -> {
                        val language = call.argument<String>("language")
                        val currency = call.argument<String>("currency")
                        if (language.isNullOrBlank() || currency !in listOf("IDR", "USD", "JPY", "CNY")) {
                            result.error("invalidPreferences", null, null)
                        } else {
                            settings.edit()
                                .putString("language", language)
                                .putString("currency", currency)
                                .apply()
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
