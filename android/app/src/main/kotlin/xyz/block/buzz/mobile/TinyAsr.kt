package xyz.block.buzz.mobile

import android.content.Context
import java.io.File

/**
 * TinyASR, compiled into builds that ran scripts/android-dictation.sh. The library and the models
 * are both optional: without them dictation reports itself unavailable.
 */
object TinyAsr {
    /** Languages of the bundled models. Keep in step with PACKS in android/tinyasr/src/lib.rs. */
    val languages = setOf("de", "fr", "en", "es", "it", "pt")

    private const val ASSETS = "tinyasr"
    private val loaded by lazy { runCatching { System.loadLibrary("buzz_tinyasr") }.isSuccess }

    fun isBundled(context: Context): Boolean =
        !context.assets.list(ASSETS).isNullOrEmpty() && loaded

    /** The models as files, unpacked again only after an app update. */
    @Synchronized
    fun modelDirectory(context: Context): File {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        val root = File(context.noBackupFilesDir, ASSETS)
        val target = File(root, info.lastUpdateTime.toString())
        if (target.isDirectory) return target
        root.deleteRecursively()
        val partial = File(root, "partial").apply { mkdirs() }
        for (name in context.assets.list(ASSETS).orEmpty()) {
            context.assets.open("$ASSETS/$name").use { input ->
                File(partial, name).outputStream().use { input.copyTo(it) }
            }
        }
        check(partial.renameTo(target)) { "Could not unpack the speech models." }
        return target
    }

    /** The device's languages TinyASR knows, most wanted first. */
    fun preferredLanguages(context: Context): List<String> {
        val locales = context.resources.configuration.locales
        return supportedLanguages((0 until locales.size()).map { locales[it].language })
    }

    /** Only [chosen] when the person chose a language, else the device's. */
    fun languagesFor(chosen: String?, context: Context): List<String> =
        if (chosen == null) preferredLanguages(context) else supportedLanguages(listOf(chosen))

    fun supportedLanguages(preferred: List<String>): List<String> =
        preferred.filter { it in languages }.distinct()

    /** [vocabulary]: words to prefer, one per line, most important first. */
    @JvmStatic
    external fun transcribe(
        directory: String,
        languages: String,
        vocabulary: String,
        pcm: FloatArray,
        sampleRate: Int,
    ): String

    @JvmStatic external fun cancel()
}
