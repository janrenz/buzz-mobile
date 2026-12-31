package xyz.block.buzz.mobile

import org.junit.Assert.assertEquals
import org.junit.Test

class ReadAloudPluginTest {
    @Test
    fun splitsLongTextAtSentenceThenWordEnds() {
        assertEquals(listOf("Kurz."), speechParts(" Kurz. ", 20))
        assertEquals(listOf("Eins zwei.", "Drei vier."), speechParts("Eins zwei. Drei vier.", 15))
        assertEquals(listOf("eins zwei", "drei"), speechParts("eins zwei drei", 11))
        assertEquals(listOf("abcd", "ef"), speechParts("abcdef", 4))
        assertEquals(emptyList<String>(), speechParts("  ", 4))
    }
}
