package xyz.block.buzz.mobile

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** File-based on-device recognition. Capture and waveform remain owned by Flutter. */
class DeviceTranscriptionPlugin(context: Context, messenger: BinaryMessenger) {
    private val context = context.applicationContext
    private val channel = MethodChannel(messenger, "buzz/transcription")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    /** The capture that may use the recognizer. Null once it finished or was cancelled. */
    @Volatile private var owner: String? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        val languages = TinyAsr.languagesFor(call.argument<String>("language"), context)
        when (call.method) {
            "isAvailable" -> result.success(isAvailable(languages))
            "cancel" -> {
                if (id != null && owner == id) {
                    owner = null
                    if (TinyAsr.isBundled(context)) TinyAsr.cancel()
                }
                result.success(null)
            }
            "prepare", "transcribe" -> {
                val path = call.argument<String>("path")
                when {
                    id == null || (call.method == "transcribe" && path == null) ->
                        result.error("arguments", "Invalid transcription request.", null)
                    !isAvailable(languages) ->
                        result.error(
                            "unavailable",
                            "On-device transcription is unavailable for this build or language.",
                            null,
                        )
                    owner != null && owner != id ->
                        result.error("busy", "Another transcription is active.", null)
                    else -> {
                        val vocabulary = call.argument<List<String>>("vocabulary").orEmpty()
                        run(id, path.takeIf { call.method == "transcribe" }, languages, vocabulary, result)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun isAvailable(languages: List<String>): Boolean = TinyAsr.isBundled(context) && languages.isNotEmpty()

    /** Unpacks the models, then recognizes [path] when there is one. */
    private fun run(
        id: String,
        path: String?,
        languages: List<String>,
        vocabulary: List<String>,
        result: MethodChannel.Result,
    ) {
        owner = id
        worker.execute {
            val outcome =
                runCatching {
                    val models = TinyAsr.modelDirectory(context)
                    if (path == null) return@runCatching null
                    val recording = RecordingDecoder.decode(path) { owner != id }
                    check(owner == id) { "cancelled" }
                    TinyAsr.transcribe(
                        models.path,
                        languages.joinToString(","),
                        vocabulary.joinToString("\n"),
                        recording.samples,
                        recording.sampleRate,
                    )
                }
            main.post {
                if (owner == id) owner = null
                outcome.fold(
                    { result.success(it) },
                    { result.error("transcription_failed", it.message, null) },
                )
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        owner = null
        worker.shutdown()
    }
}
