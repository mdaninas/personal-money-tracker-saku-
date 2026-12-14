package id.sakuku.saku

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val settings = getSharedPreferences("settings", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.sakuku.saku/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ledgerPath" -> result.success(noBackupFilesDir.resolve("ledger.json").absolutePath)
                    "readLanguage" -> result.success(settings.getString("language", "id"))
                    "saveLanguage" -> {
                        val code = call.arguments as? String
                        if (code.isNullOrBlank()) {
                            result.error("invalidLanguage", null, null)
                        } else {
                            settings.edit().putString("language", code).apply()
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
