package bf.boucle.boucle

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity : la fenêtre d'empreinte digitale d'Android en a besoin.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boucle/ecran").setMethodCallHandler { appel, reponse ->
            if (appel.method != "proteger") {
                reponse.notImplemented()
                return@setMethodCallHandler
            }
            // Ni capture d'écran, ni aperçu dans les applications récentes.
            if (appel.arguments == true) {
                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
            reponse.success(null)
        }
    }
}
