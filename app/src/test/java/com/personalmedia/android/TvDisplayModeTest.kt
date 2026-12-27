package com.personalmedia.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TvDisplayModeTest {
    @Test fun automaticFollowsHardwareDetection() {
        assertTrue(useTvDisplay(TvDisplayMode.AUTO, true))
        assertFalse(useTvDisplay(TvDisplayMode.AUTO, false))
    }

    @Test fun explicitChoiceOverridesUnusualTvFirmware() {
        assertTrue(useTvDisplay(TvDisplayMode.TV, false))
        assertFalse(useTvDisplay(TvDisplayMode.HANDHELD, true))
    }

    @Test fun missingOrUnknownStoredValueDefaultsSafely() {
        assertEquals(TvDisplayMode.AUTO, TvDisplayMode.fromSetting(null))
        assertEquals(TvDisplayMode.AUTO, TvDisplayMode.fromSetting("unexpected"))
        assertEquals(TvDisplayMode.TV, TvDisplayMode.fromSetting("tv"))
        assertEquals(TvDisplayMode.HANDHELD, TvDisplayMode.fromSetting("handheld"))
    }
}
