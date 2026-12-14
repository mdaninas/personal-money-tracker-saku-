package id.sakuku.saku

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.sakuku.saku/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ledgerPath" -> result.success(noBackupFilesDir.resolve("ledger.json").absolutePath)
                    else -> result.notImplemented()
                }
            }
    }
}
