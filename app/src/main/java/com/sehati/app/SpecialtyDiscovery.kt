package com.sehati.app

import java.util.Locale

/** Search, ordering and category filters mirrored from Flutter specialty discovery. */
val FEATURED_SPECIALTY_NAMES: List<String> = listOf(
    "صدرية", "قلبية", "أعصاب", "عظمية ومفاصل", "جلدية", "جهاز هضمي",
    "كلية", "طب الأطفال", "نسائية وتوليد", "أورام", "غدد صماء وسكري", "باطنية"
)

fun normalizeSpecialtyQuery(value: String): String = value.lowercase(Locale.ROOT)
    .replace("أ", "ا")
    .replace("إ", "ا")
    .replace("آ", "ا")
    .replace("ة", "ه")
    .replace("ى", "ي")
    .replace(Regex("[\\s\\u064B-\\u065F\\u0670]"), "")

fun discoverSpecialties(
    query: String,
    filter: String = "all",
    popularOrder: List<String> = emptyList(),
    nearbyOrder: List<String> = emptyList(),
    catalog: List<Spec> = SPECIALTIES
): List<Spec> {
    val normalizedQuery = normalizeSpecialtyQuery(query)
    val matches = catalog.filter { item ->
        normalizedQuery.isEmpty() ||
            normalizeSpecialtyQuery(item.name).contains(normalizedQuery) ||
            item.aliases.any { normalizeSpecialtyQuery(it).contains(normalizedQuery) }
    }.toMutableList()

    when (filter) {
        "popular" -> {
            matches.removeAll { it.name !in popularOrder }
            val order = popularOrder.withIndex().associate { it.value to it.index }
            matches.sortBy { order[it.name] ?: Int.MAX_VALUE }
        }
        "nearby" -> {
            matches.removeAll { it.name !in nearbyOrder }
            val order = nearbyOrder.withIndex().associate { it.value to it.index }
            matches.sortBy { order[it.name] ?: Int.MAX_VALUE }
        }
        "children" -> matches.removeAll { item ->
            val name = normalizeSpecialtyQuery(item.name)
            !name.contains("اطفال") &&
                !(name.contains("حديثي") && name.contains("ولاد")) &&
                !name.contains("الاموالجنين")
        }
        else -> {
            val originalOrder = catalog.withIndex().associate { it.value.name to it.index }
            val featuredOrder = FEATURED_SPECIALTY_NAMES.withIndex()
                .associate { it.value to it.index }
            matches.sortWith(
                compareBy<Spec> { featuredOrder[it.name] ?: Int.MAX_VALUE }
                    .thenBy { originalOrder[it.name] ?: Int.MAX_VALUE }
            )
        }
    }
    return matches
}

fun specialtyDisplayName(item: Spec): String = when (item.name) {
    "صدرية" -> "طب الصدرية"
    "قلبية" -> "القلب"
    "أعصاب" -> "الأعصاب"
    "عظمية ومفاصل" -> "العظام"
    "جلدية" -> "الجلدية"
    "جهاز هضمي" -> "الجهاز الهضمي"
    "كلية" -> "الكلى والمسالك"
    "طب الأطفال" -> "الأطفال"
    "نسائية وتوليد" -> "النسائية والتوليد"
    "أورام" -> "الأورام"
    "غدد صماء وسكري" -> "الغدد الصماء"
    "باطنية" -> "الطب الباطني"
    else -> item.name
}
