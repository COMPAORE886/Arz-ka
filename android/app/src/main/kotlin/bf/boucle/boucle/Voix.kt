package bf.boucle.boucle

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// Le micro d'Arzèka. Par défaut, la reconnaissance qui reste dans le téléphone (Android 12 et plus) ;
// le service vocal du système seulement si la personne l'a choisi en sachant qu'il peut passer par Internet.
// Arzèka ne reçoit que le texte : aucun son n'est gardé ni envoyé par l'application.
class Voix(private val activite: Activity, messager: BinaryMessenger) : RecognitionListener, EventChannel.StreamHandler {
    private val methodes = MethodChannel(messager, "app/voix")
    private var puits: EventChannel.EventSink? = null
    private var reconnaisseur: SpeechRecognizer? = null
    private var enAttente: MethodChannel.Result? = null
    private var surAppareil = true

    init {
        methodes.setMethodCallHandler(this::traiter)
        EventChannel(messager, "app/voix/evenements").setStreamHandler(this)
    }

    private fun surAppareilDisponible() = Build.VERSION.SDK_INT >= 31 && SpeechRecognizer.isOnDeviceRecognitionAvailable(activite)

    private fun aLeMicro() = activite.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun traiter(appel: MethodCall, reponse: MethodChannel.Result) {
        when (appel.method) {
            "etat" -> reponse.success(mapOf("surAppareil" to surAppareilDisponible(), "systeme" to SpeechRecognizer.isRecognitionAvailable(activite)))
            "ecouter" -> {
                surAppareil = appel.argument<Boolean>("surAppareil") ?: true
                if (aLeMicro()) {
                    demarrer(reponse)
                } else {
                    enAttente?.success("permission-refusee")
                    enAttente = reponse
                    activite.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), CODE)
                }
            }
            "arreter" -> {
                reconnaisseur?.stopListening()
                reponse.success(null)
            }
            "annuler" -> {
                liberer()
                reponse.success(null)
            }
            else -> reponse.notImplemented()
        }
    }

    /// Vrai si la réponse concernait le micro.
    fun surPermission(code: Int, resultats: IntArray): Boolean {
        if (code != CODE) return false
        val reponse = enAttente ?: return true
        enAttente = null
        if (resultats.firstOrNull() == PackageManager.PERMISSION_GRANTED) demarrer(reponse) else reponse.success("permission-refusee")
        return true
    }

    private fun demarrer(reponse: MethodChannel.Result) {
        liberer()
        val r = if (surAppareil) {
            if (!surAppareilDisponible()) return reponse.success("pas-sur-appareil")
            SpeechRecognizer.createOnDeviceSpeechRecognizer(activite)
        } else {
            if (!SpeechRecognizer.isRecognitionAvailable(activite)) return reponse.success("indisponible")
            SpeechRecognizer.createSpeechRecognizer(activite)
        }
        r.setRecognitionListener(this)
        val intention = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "fr-FR")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        reconnaisseur = r
        r.startListening(intention)
        reponse.success("ecoute")
    }

    fun liberer() {
        reconnaisseur?.destroy()
        reconnaisseur = null
    }

    private fun envoyer(evenement: Map<String, Any?>) {
        puits?.success(evenement)
    }

    private fun texte(resultats: Bundle?) = resultats?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        puits = events
    }

    override fun onCancel(arguments: Any?) {
        puits = null
    }

    override fun onReadyForSpeech(params: Bundle?) {}
    override fun onBeginningOfSpeech() {}
    override fun onRmsChanged(rmsdB: Float) = envoyer(mapOf("type" to "niveau", "valeur" to rmsdB.toDouble()))
    override fun onBufferReceived(buffer: ByteArray?) {}
    override fun onEndOfSpeech() = envoyer(mapOf("type" to "fin"))
    override fun onPartialResults(partialResults: Bundle?) = envoyer(mapOf("type" to "partiel", "texte" to texte(partialResults)))
    override fun onEvent(eventType: Int, params: Bundle?) {}

    override fun onResults(results: Bundle?) {
        envoyer(mapOf("type" to "final", "texte" to texte(results)))
        liberer()
    }

    override fun onError(error: Int) {
        envoyer(mapOf("type" to "erreur", "code" to error))
        liberer()
    }

    companion object {
        private const val CODE = 4207
    }
}
