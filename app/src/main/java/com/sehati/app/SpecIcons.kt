package com.sehati.app

import android.graphics.BitmapFactory

import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp

/** Uses the dedicated neon PNG artwork from icons.zip first; legacy WebP files are fallback only. */
@Composable
fun SpecImage(s: Spec, size: Dp) {
    val ctx = LocalContext.current
    // Keep every specialty on dedicated 3D PNG artwork. These aliases cover newer
    // specialties that do not yet have a one-to-one illustration in drawable-nodpi.
    val artworkAliases = mapOf(
        "anesthesia" to "steth",
        "geriatrics" to "family",
        "occupational" to "physio",
        "public_health" to "virus",
        "travel_medicine" to "ambulance",
        "forensic" to "lab",
        "palliative" to "heart",
        "pain" to "spine",
        "sleep" to "brain",
        "rehab" to "physio",
        "genetics" to "virus",
        "metabolic" to "thyroid",
        "pediatric_cardiology" to "heart",
        "pediatric_neurology" to "brain",
        "child_psych" to "brain",
        "pediatric_oncology" to "tumor",
        "maternal_fetal" to "pregnant",
        "breast_surgery" to "tumor",
        "colorectal" to "intestines",
        "transplant" to "kidney",
        "vascular_surgery" to "vessels",
        "interventional_radiology" to "xray",
        "nuclear_medicine" to "lab",
        "pathology" to "lab",
        "clinical_pathology" to "blood",
        "radiation_oncology" to "tumor"
    )
    val res = remember(s.img) {
        val artworkKey = artworkAliases[s.img] ?: s.img
        val legacyKey = when (artworkKey) {
            "knee", "bone_surgery" -> "bones"
            "pregnant" -> "women"
            else -> s.img
        }
        val candidates = listOf("sp_" + artworkKey, "spec_" + legacyKey)
        candidates.firstNotNullOfOrNull { name ->
            ctx.resources.getIdentifier(name, "drawable", ctx.packageName).takeIf { it != 0 }
        } ?: 0
    }

    val artwork = remember(res) {
        if (res != 0) BitmapFactory.decodeResource(ctx.resources, res)?.asImageBitmap() else null
    }

    if (artwork != null) {
        Image(bitmap = artwork, contentDescription = s.name, modifier = Modifier.size(size))
        return
    }

    val vector = when (s.img) {
        "eye", "eye_surgery" -> Icons.Filled.Visibility
        "heart", "heart_surgery", "vessels", "pregnant", "fertility", "uterus" -> Icons.Filled.Favorite
        "child", "newborn", "child_surgery", "tooth_kid" -> Icons.Filled.ChildCare
        "brain", "psych", "brain_surgery" -> Icons.Filled.Psychology
        "knee", "bone_surgery", "spine", "rheum", "hand_surgery", "jaw",
        "braces", "implant", "gums", "rootcanal", "bariatric", "scalpel" -> Icons.Filled.Healing
        "ent", "hearing", "larynx" -> Icons.Filled.Hearing
        "skin", "hair", "plastic" -> Icons.Filled.Face
        "lungs", "lung_surgery" -> Icons.Filled.Air
        "nutrition", "intestines", "stomach_surgery" -> Icons.Filled.Restaurant
        "physio", "sport" -> Icons.Filled.DirectionsRun
        "ambulance" -> Icons.Filled.LocalHospital
        "xray", "lab", "tumor", "tumor_surgery" -> Icons.Filled.Science
        "thyroid", "blood", "virus", "allergy", "thyroid_surgery" -> Icons.Filled.Biotech
        "kidney", "bladder", "liver", "organs" -> Icons.Filled.WaterDrop
        "family", "steth", "tooth", "anesthesia", "occupational", "travel_medicine" -> Icons.Filled.MedicalServices
        "geriatrics", "palliative" -> Icons.Filled.Favorite
        "public_health", "forensic" -> Icons.Filled.Science
        "pain", "breast_surgery", "vascular_surgery" -> Icons.Filled.Healing
        "sleep" -> Icons.Filled.AccessTime
        "rehab" -> Icons.Filled.DirectionsRun
        "genetics", "metabolic", "transplant" -> Icons.Filled.Biotech
        "pediatric_cardiology", "maternal_fetal" -> Icons.Filled.Favorite
        "pediatric_neurology", "child_psych" -> Icons.Filled.Psychology
        "pediatric_oncology", "interventional_radiology", "nuclear_medicine",
        "pathology", "clinical_pathology", "radiation_oncology" -> Icons.Filled.Science
        "colorectal" -> Icons.Filled.Restaurant
        else -> Icons.Filled.MedicalServices
    }

    Icon(
        imageVector = vector,
        contentDescription = s.name,
        modifier = Modifier.size(size),
        tint = Color(0xFF7CEBFF)
    )
}
