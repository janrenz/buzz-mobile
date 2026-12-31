package xyz.block.buzz.mobile

import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals

class TinyAsrTest {
    @Test
    fun keepsSupportedLanguagesInTheDevicesOrder() {
        assertEquals(listOf("de", "en"), TinyAsr.supportedLanguages(listOf("de", "pl", "en", "de")))
        assertEquals(emptyList(), TinyAsr.supportedLanguages(listOf("ja")))
    }

    @Test
    fun averagesChannelsAndGrows() {
        val samples = RecordingDecoder.Samples()
        samples.append(pcm(16384, 0, -16384, -16384), channels = 2)
        assertContentEquals(floatArrayOf(0.25f, -0.5f), samples.toArray())
        samples.append(pcm(*ShortArray(200_000)), channels = 1)
        assertEquals(200_002, samples.toArray().size)
    }

    private fun pcm(vararg values: Short): ByteBuffer =
        ByteBuffer.allocateDirect(values.size * 2).order(ByteOrder.nativeOrder()).apply {
            asShortBuffer().put(values)
        }
}
