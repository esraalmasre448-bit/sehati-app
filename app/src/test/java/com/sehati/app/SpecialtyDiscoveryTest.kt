package com.sehati.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SpecialtyDiscoveryTest {
    @Test
    fun normalizesArabicLettersDiacriticsAndWhitespace() {
        assertEquals("الامالقلب", normalizeSpecialtyQuery("آلامُ القَلْب"))
        assertEquals("جلديه", normalizeSpecialtyQuery("جلديّة"))
        assertEquals("الاعصاب", normalizeSpecialtyQuery("الأعصاب"))
        assertEquals("حديثيالولاده", normalizeSpecialtyQuery("حديثي الولادة"))
        assertEquals("عليالهدي", normalizeSpecialtyQuery("على  الهدى"))
    }

    @Test
    fun keepsWholeCatalogAndPlacesFeaturedTwelveFirst() {
        val result = discoverSpecialties(query = "")
        assertEquals(SPECIALTIES.size, result.size)
        assertEquals(FEATURED_SPECIALTY_NAMES, result.take(12).map { it.name })
        assertEquals(
            listOf(
                "طب الصدرية", "القلب", "الأعصاب", "العظام", "الجلدية",
                "الجهاز الهضمي", "الكلى والمسالك", "الأطفال",
                "النسائية والتوليد", "الأورام", "الغدد الصماء", "الطب الباطني"
            ),
            result.take(12).map(::specialtyDisplayName)
        )
    }

    @Test
    fun searchesNormalizedNamesAndAliases() {
        val result = discoverSpecialties(query = "طب الاطفال")
        assertTrue(result.any { it.name == "طب الأطفال" })
    }

    @Test
    fun popularAndNearbyFiltersPreserveServerProvidedOrder() {
        val popular = discoverSpecialties(
            query = "", filter = "popular",
            popularOrder = listOf("قلبية", "صدرية")
        )
        val nearby = discoverSpecialties(
            query = "", filter = "nearby",
            nearbyOrder = listOf("جلدية", "أعصاب")
        )
        assertEquals(listOf("قلبية", "صدرية"), popular.map { it.name })
        assertEquals(listOf("جلدية", "أعصاب"), nearby.map { it.name })
    }

    @Test
    fun childrenFilterIncludesPediatricsNewbornAndMaternalFetal() {
        val result = discoverSpecialties(query = "", filter = "children")
        assertTrue(result.any { it.name == "طب الأطفال" })
        assertTrue(result.any { it.name == "حديثي الولادة" })
        assertTrue(result.any { it.name == "طب الأم والجنين" })
        assertTrue(result.none { it.name == "طب الأسنان" })
    }
}
