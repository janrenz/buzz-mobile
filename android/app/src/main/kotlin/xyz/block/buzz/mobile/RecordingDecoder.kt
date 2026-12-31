package xyz.block.buzz.mobile

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Mono samples in [-1, 1]. */
class DecodedRecording(val samples: FloatArray, val sampleRate: Int)

/** Decodes a finished recording (AAC in MP4, or WAV) into memory. */
object RecordingDecoder {
    private const val TIMEOUT_US = 10_000L

    fun decode(path: String, isCancelled: () -> Boolean): DecodedRecording {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            val track =
                (0 until extractor.trackCount).firstOrNull {
                    extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
                } ?: error("The saved recording has no audio.")
            extractor.selectTrack(track)
            val format = extractor.getTrackFormat(track)
            val codec = MediaCodec.createDecoderByType(requireNotNull(format.getString(MediaFormat.KEY_MIME)))
            try {
                codec.configure(format, null, null, 0)
                codec.start()
                return drain(extractor, codec, format, isCancelled)
            } finally {
                codec.release()
            }
        } finally {
            extractor.release()
        }
    }

    private fun drain(
        extractor: MediaExtractor,
        codec: MediaCodec,
        input: MediaFormat,
        isCancelled: () -> Boolean,
    ): DecodedRecording {
        var rate = input.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        var channels = input.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        val samples = Samples()
        val info = MediaCodec.BufferInfo()
        var inputDone = false
        while (true) {
            check(!isCancelled()) { "cancelled" }
            if (!inputDone) {
                val index = codec.dequeueInputBuffer(TIMEOUT_US)
                if (index >= 0) {
                    val size = extractor.readSampleData(requireNotNull(codec.getInputBuffer(index)), 0)
                    if (size < 0) {
                        codec.queueInputBuffer(index, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        inputDone = true
                    } else {
                        codec.queueInputBuffer(index, 0, size, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
            }
            val index = codec.dequeueOutputBuffer(info, TIMEOUT_US)
            if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                val output = codec.outputFormat
                rate = output.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                channels = output.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                val encoding =
                    if (output.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        output.getInteger(MediaFormat.KEY_PCM_ENCODING)
                    } else {
                        AudioFormat.ENCODING_PCM_16BIT
                    }
                check(encoding == AudioFormat.ENCODING_PCM_16BIT) { "Unsupported recording format." }
            } else if (index >= 0) {
                val buffer = requireNotNull(codec.getOutputBuffer(index))
                buffer.position(info.offset).limit(info.offset + info.size)
                samples.append(buffer, channels)
                codec.releaseOutputBuffer(index, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                    return DecodedRecording(samples.toArray(), rate)
                }
            }
        }
    }

    /** Grows without boxing: five minutes are 13 million samples. */
    class Samples {
        private var data = FloatArray(1 shl 16)
        private var size = 0

        /** Averages interleaved 16-bit [channels] into one. */
        fun append(pcm: ByteBuffer, channels: Int) {
            val shorts = pcm.order(ByteOrder.nativeOrder()).asShortBuffer()
            val frames = shorts.remaining() / channels
            if (size + frames > data.size) data = data.copyOf(maxOf(data.size * 2, size + frames))
            repeat(frames) {
                var sum = 0
                repeat(channels) { sum += shorts.get() }
                data[size++] = sum / (32768f * channels)
            }
        }

        fun toArray(): FloatArray = data.copyOf(size)
    }
}
