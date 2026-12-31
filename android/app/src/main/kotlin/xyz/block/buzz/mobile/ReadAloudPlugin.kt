package xyz.block.buzz.mobile

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.textclassifier.TextClassificationManager
import android.view.textclassifier.TextLanguage
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

/** Reads one message at a time with the device's own text-to-speech engine. */
internal class ReadAloudPlugin(context: Context, messenger: BinaryMessenger) {
    private val context = context.applicationContext
    private val channel = MethodChannel(messenger, "buzz/read_aloud")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val audio = this.context.getSystemService(AudioManager::class.java)
    private val speech =
        AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
    private val focus =
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(speech)
            .setOnAudioFocusChangeListener({ change -> if (change <= AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) finish(reading) }, main)
            .build()

    private var engine: TextToSpeech? = null

    /** The reading in progress. Null once it finished or was stopped. Main thread only. */
    private var reading: String? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "speak" -> {
                val id = call.argument<String>("id")
                val parts = call.argument<List<String>>("parts").orEmpty().flatMap(::speechParts)
                if (id == null || parts.isEmpty()) {
                    result.error("arguments", "Nothing to read.", null)
                } else {
                    speak(id, parts, result)
                }
            }
            "stop" -> {
                finish(reading)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun speak(id: String, parts: List<String>, result: MethodChannel.Result) {
        finish(reading)
        reading = id
        withEngine { tts ->
            if (reading != id) return@withEngine result.success(false)
            if (tts == null) {
                reading = null
                return@withEngine result.error("unavailable", "No speech engine.", null)
            }
            worker.execute {
                val language = detectLanguage(parts.joinToString("\n"))
                main.post {
                    if (reading != id) return@post result.success(false)
                    start(tts, id, parts, language, result)
                }
            }
        }
    }

    private fun start(tts: TextToSpeech, id: String, parts: List<String>, language: Locale?, result: MethodChannel.Result) {
        val spoken = listOfNotNull(language, Locale.getDefault())
            .firstOrNull { tts.isLanguageAvailable(it) >= TextToSpeech.LANG_AVAILABLE }
        if (spoken != null) tts.setLanguage(spoken)
        audio.requestAudioFocus(focus)
        val queued = parts.withIndex().all { (index, part) ->
            val last = if (index == parts.lastIndex) LAST else PART
            tts.speak(part, TextToSpeech.QUEUE_ADD, null, "$last$id") == TextToSpeech.SUCCESS
        }
        if (queued) {
            result.success(true)
        } else {
            finish(id)
            result.error("failed", "The speech engine did not start.", null)
        }
    }

    /** Hands over a ready engine, or null when the device has none. */
    private fun withEngine(ready: (TextToSpeech?) -> Unit) {
        engine?.let { return ready(it) }
        var created: TextToSpeech? = null
        // The callback can arrive before the constructor returns.
        created = TextToSpeech(context) { status ->
            main.post {
                val tts = created
                if (status != TextToSpeech.SUCCESS || tts == null) {
                    tts?.shutdown()
                    return@post ready(null)
                }
                if (worker.isShutdown) return@post tts.shutdown()
                // A second request while this one started already has an engine.
                engine?.let {
                    tts.shutdown()
                    return@post ready(it)
                }
                tts.setAudioAttributes(speech)
                tts.setOnUtteranceProgressListener(progress)
                engine = tts
                ready(tts)
            }
        }
    }

    private val progress = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String) = Unit

        override fun onDone(utteranceId: String) {
            if (utteranceId.startsWith(LAST)) end(utteranceId)
        }

        @Suppress("OVERRIDE_DEPRECATION")
        override fun onError(utteranceId: String) = end(utteranceId)

        override fun onError(utteranceId: String, errorCode: Int) = end(utteranceId)

        private fun end(utteranceId: String) {
            main.post { finish(utteranceId.drop(1)) }
        }
    }

    /** Ends the reading [id] and tells Flutter, unless another one took over. */
    private fun finish(id: String?) {
        if (id == null || reading != id) return
        reading = null
        engine?.stop()
        audio.abandonAudioFocusRequest(focus)
        channel.invokeMethod("finished", id)
    }

    /** The language of [text], recognized on the device. Null when it is unclear. */
    private fun detectLanguage(text: String): Locale? = runCatching {
        val classifier = context.getSystemService(TextClassificationManager::class.java).textClassifier
        val found = classifier.detectLanguage(TextLanguage.Request.Builder(text.take(DETECTION_LENGTH)).build())
        if (found.localeHypothesisCount == 0) return@runCatching null
        val locale = found.getLocale(0)
        if (found.getConfidenceScore(locale) < MIN_CONFIDENCE) return@runCatching null
        // Keep the region people chose for their own language, such as de-AT.
        Locale.getDefault().takeIf { it.language == locale.language } ?: locale.toLocale()
    }.getOrNull()

    fun dispose() {
        finish(reading)
        channel.setMethodCallHandler(null)
        worker.shutdown()
        engine?.shutdown()
        engine = null
    }

    private companion object {
        const val LAST = "l"
        const val PART = "p"
        const val DETECTION_LENGTH = 1000
        const val MIN_CONFIDENCE = 0.5f
    }
}

/** Splits [text] at sentence or word ends so that no part exceeds what an engine accepts. */
internal fun speechParts(text: String, limit: Int = TextToSpeech.getMaxSpeechInputLength()): List<String> {
    val parts = mutableListOf<String>()
    var rest = text.trim()
    while (rest.length > limit) {
        val head = rest.substring(0, limit)
        val sentence = head.lastIndexOfAny(listOf(". ", "! ", "? ")) + 1
        val word = head.lastIndexOf(' ')
        val cut = when {
            sentence > 0 -> sentence
            word > 0 -> word
            head.last().isHighSurrogate() && limit > 1 -> limit - 1
            else -> limit
        }
        parts += rest.substring(0, cut).trim()
        rest = rest.substring(cut).trim()
    }
    if (rest.isNotEmpty()) parts += rest
    return parts
}
