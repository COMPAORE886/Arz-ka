package bf.boucle.boucle

import android.content.Intent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity : la fenêtre d'empreinte digitale d'Android en a besoin.
class MainActivity : FlutterFragmentActivity() {
    private var voix: Voix? = null
    private var nuage: Nuage? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voix = Voix(this, flutterEngine.dartExecutor.binaryMessenger)
        nuage = Nuage(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app/ecran").setMethodCallHandler { appel, reponse ->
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

    @Deprecated("Le micro passe encore par cette réponse sur FragmentActivity.")
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (voix?.surPermission(requestCode, grantResults) != true) {
            @Suppress("DEPRECATION")
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    @Deprecated("La fenêtre « Enregistrer sous » répond encore par ici sur FragmentActivity.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (nuage?.surResultat(requestCode, resultCode, data) != true) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        voix?.liberer()
        super.onDestroy()
    }
}
