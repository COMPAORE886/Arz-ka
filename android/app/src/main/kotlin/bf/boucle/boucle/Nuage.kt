package bf.boucle.boucle

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// La copie chiffrée : un document choisi par la personne dans la fenêtre « Enregistrer sous » d'Android
// (Google Drive, OneDrive, un dossier…), réécrit à chaque copie. Arzèka n'a pas accès à Internet :
// c'est l'application de l'hébergeur qui envoie le fichier, déjà chiffré.
class Nuage(private val activite: Activity, messager: BinaryMessenger) {
    private var enAttente: MethodChannel.Result? = null

    init {
        MethodChannel(messager, "app/nuage").setMethodCallHandler(this::traiter)
    }

    private fun traiter(appel: MethodCall, reponse: MethodChannel.Result) {
        when (appel.method) {
            "choisir" -> {
                enAttente?.success(null)
                enAttente = reponse
                val intention = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/octet-stream"
                    putExtra(Intent.EXTRA_TITLE, appel.argument<String>("nom") ?: "arzeka-copie.arzeka")
                }
                activite.startActivityForResult(intention, CODE)
            }
            "ecrire" -> {
                val uri = Uri.parse(appel.argument<String>("uri"))
                val octets = appel.argument<ByteArray>("octets") ?: ByteArray(0)
                // Hors du fil de l'écran : l'hébergeur peut prendre son temps.
                Thread {
                    val ok = try {
                        activite.contentResolver.openOutputStream(uri, "wt")?.use { it.write(octets) } ?: throw IllegalStateException()
                        activite.contentResolver.openInputStream(uri)?.use { it.readBytes() }?.contentEquals(octets) == true
                    } catch (e: Exception) {
                        false
                    }
                    activite.runOnUiThread { reponse.success(ok) }
                }.start()
            }
            "oublier" -> {
                try {
                    activite.contentResolver.releasePersistableUriPermission(
                        Uri.parse(appel.argument<String>("uri")),
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                    )
                } catch (e: Exception) {
                    // L'accès était déjà rendu.
                }
                reponse.success(null)
            }
            else -> reponse.notImplemented()
        }
    }

    /// Vrai si le résultat concernait la copie.
    fun surResultat(code: Int, resultat: Int, donnees: Intent?): Boolean {
        if (code != CODE) return false
        val reponse = enAttente ?: return true
        enAttente = null
        val uri = donnees?.data
        if (resultat != Activity.RESULT_OK || uri == null) {
            reponse.success(null)
            return true
        }
        // Garder l'accès au document après un redémarrage du téléphone.
        try {
            activite.contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
        } catch (e: SecurityException) {
            // Certains hébergeurs ne l'accordent pas : la copie marchera tant que l'application reste ouverte.
        }
        reponse.success(mapOf("uri" to uri.toString(), "lieu" to lieu(uri)))
        return true
    }

    private fun lieu(uri: Uri): String = when (uri.authority) {
        "com.google.android.apps.docs.storage" -> "Google Drive"
        "com.microsoft.skydrive.content.StorageAccessProvider" -> "OneDrive"
        "com.dropbox.product.android.dbapp.document_provider.documents" -> "Dropbox"
        "com.android.providers.downloads.documents" -> "Téléchargements"
        "com.android.externalstorage.documents" -> "la mémoire du téléphone"
        else -> uri.authority ?: "un dossier"
    }

    companion object {
        private const val CODE = 4208
    }
}
