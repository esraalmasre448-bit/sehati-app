package com.sehati.app

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** تخصص معتمد: name هو القيمة الوحيدة التي تُحفظ عند الطبيب وتُبحث عند المريض. img اسم الصورة (sp_<img>.png). */
class Spec(val name: String, val img: String, val group: String, val aliases: List<String> = emptyList())

val SPEC_GROUPS: List<String> = listOf("الأسنان", "الأطفال والنساء", "طب عام وباطني", "القلب والأعصاب والنفس", "العظام والتأهيل", "العيون والأذن والجلد", "الجراحات", "أورام وفحوصات وطوارئ", "التخصصات التشخيصية والمخبرية", "الطب الوقائي والتخصصات الدقيقة")

val SPECIALTIES: List<Spec> = listOf(
    Spec("طب الأسنان", "tooth", "الأسنان", listOf("أسنان", "اسنان", "طب اسنان", "الأسنان", "طبيب أسنان", "اسنان ولثة")),
    Spec("تقويم أسنان", "braces", "الأسنان", listOf("تقويم", "تقويم الأسنان", "تقويم اسنان")),
    Spec("زراعة أسنان", "implant", "الأسنان", listOf("زراعة الأسنان", "زراعة اسنان", "زرع الأسنان")),
    Spec("أسنان أطفال", "tooth_kid", "الأسنان", listOf("طب أسنان الأطفال", "اسنان اطفال", "أسنان الأطفال")),
    Spec("لثة وأنسجة داعمة", "gums", "الأسنان", listOf("أمراض اللثة", "لثة", "معالجة لثة")),
    Spec("معالجة لبية", "rootcanal", "الأسنان", listOf("لبية", "حشوات وعصب", "علاج العصب", "ترميمية أسنان")),
    Spec("جراحة فم وفكين", "jaw", "الأسنان", listOf("جراحة الفم والفكين", "جراحة فكين", "جراحة وجه وفكين", "جراحة وجه وتجميل أسنان")),
    Spec("طب الأطفال", "child", "الأطفال والنساء", listOf("أطفال", "اطفال", "طب اطفال", "الأطفال", "طبيب أطفال")),
    Spec("حديثي الولادة", "newborn", "الأطفال والنساء", listOf("خدج", "حاضنات", "طب الوليد", "ولدان")),
    Spec("نسائية وتوليد", "pregnant", "الأطفال والنساء", listOf("نسائية", "نسائيه", "نسائية وتوليد", "نسائية و توليد", "طب النساء", "النسائية", "توليد", "أمراض نسائية")),
    Spec("عقم وإخصاب", "fertility", "الأطفال والنساء", listOf("عقم", "إخصاب", "أطفال أنابيب", "العقم")),
    Spec("جراحة أطفال", "child_surgery", "الأطفال والنساء", listOf("جراحة الأطفال", "جراحة اطفال", "جراح أطفال")),
    Spec("جراحة نسائية", "uterus", "الأطفال والنساء", listOf("الجراحة النسائية", "جراحة نسائية وتوليد")),
    Spec("طب عام", "steth", "طب عام وباطني", listOf("عام", "طبيب عام", "ممارس عام", "الطب العام")),
    Spec("طب الأسرة", "family", "طب عام وباطني", listOf("أسرة", "طب اسرة", "الأسرة", "طب الأسرة والمجتمع")),
    Spec("باطنية", "organs", "طب عام وباطني", listOf("الباطنية", "باطنة", "داخلية", "أمراض باطنية", "طب باطني")),
    Spec("جهاز هضمي", "intestines", "طب عام وباطني", listOf("هضمية", "الجهاز الهضمي", "هضمي", "أمراض هضمية", "هضمية أطفال")),
    Spec("أمراض الكبد", "liver", "طب عام وباطني", listOf("كبد", "الكبد", "أمراض الكبد والجهاز الهضمي")),
    Spec("صدرية", "lungs", "طب عام وباطني", listOf("الصدرية", "صدر", "رئة", "أمراض صدرية", "صدرية وتنفسية")),
    Spec("كلية", "kidney", "طب عام وباطني", listOf("الكلية", "أمراض الكلى", "كلى", "الكلى", "كلية أطفال", "جراحة كلى وزرع")),
    Spec("مسالك بولية", "bladder", "طب عام وباطني", listOf("بولية", "المسالك البولية", "جراحة بولية", "أمراض تناسلية")),
    Spec("غدد صماء وسكري", "thyroid", "طب عام وباطني", listOf("غدد", "سكري", "الغدد الصماء", "الغدد", "غدد وسكري", "سكري وغدة درقية")),
    Spec("أمراض الدم", "blood", "طب عام وباطني", listOf("دم", "الدم", "أمراض دم", "دم أطفال")),
    Spec("أمراض معدية", "virus", "طب عام وباطني", listOf("الأمراض المعدية", "امراض معدية", "أمراض إنتانية")),
    Spec("حساسية ومناعة", "allergy", "طب عام وباطني", listOf("الحساسية", "المناعة", "حساسية", "أمراض المناعة")),
    Spec("تغذية", "nutrition", "طب عام وباطني", listOf("التغذية", "تغذية علاجية", "حمية")),
    Spec("قلبية", "heart", "القلب والأعصاب والنفس", listOf("قلب", "القلب", "طب القلب", "أمراض القلب", "قلبية وأوعية", "قلبية وشرايين", "قلبية أطفال", "ضغط وشرايين")),
    Spec("أوعية دموية", "vessels", "القلب والأعصاب والنفس", listOf("الأوعية الدموية", "جراحة الأوعية", "وعائية", "جراحة وعائية")),
    Spec("أعصاب", "brain", "القلب والأعصاب والنفس", listOf("عصبية", "الأعصاب", "أمراض عصبية", "دماغ وأعصاب")),
    Spec("طب نفسي", "psych", "القلب والأعصاب والنفس", listOf("نفسية", "نفسي", "الطب النفسي", "أمراض نفسية", "صحة نفسية", "طب نفسي أطفال", "إدمان وعلاج نفسي")),
    Spec("عظمية ومفاصل", "knee", "العظام والتأهيل", listOf("عظام", "عظمية", "العظام", "طب العظام", "جراحة عظمية", "عظام ومفاصل")),
    Spec("روماتيزم", "rheum", "العظام والتأهيل", listOf("الروماتيزم", "رثية", "أمراض رثوية")),
    Spec("علاج فيزيائي", "physio", "العظام والتأهيل", listOf("فيزيائي", "فيزيو", "العلاج الفيزيائي", "تأهيل", "علاج طبيعي", "أطراف صناعية وتأهيل", "علاج وظيفي")),
    Spec("طب رياضي", "sport", "العظام والتأهيل", listOf("الطب الرياضي", "إصابات رياضية")),
    Spec("طب العيون", "eye", "العيون والأذن والجلد", listOf("عيون", "عيون وجراحة العين", "طبيب عيون", "طب عيون", "العيون", "عين", "طب العيون العصبي", "عيون أطفال")),
    Spec("أنف وأذن وحنجرة", "ent", "العيون والأذن والجلد", listOf("أذن وأنف وحنجرة", "انف واذن وحنجرة", "أذنية", "اذن انف حنجرة", "أنف أذن حنجرة", "ENT")),
    Spec("سمعيات ونطق", "hearing", "العيون والأذن والجلد", listOf("سمعيات", "نطق", "معالجة نطق", "تأهيل نطق")),
    Spec("جلدية", "skin", "العيون والأذن والجلد", listOf("الجلدية", "جلدية وتناسلية", "أمراض جلدية", "جلد", "جلدية وتجميل")),
    Spec("شعر وزراعة", "hair", "العيون والأذن والجلد", listOf("زراعة الشعر", "أمراض الشعر", "تساقط الشعر")),
    Spec("جراحة عامة", "scalpel", "الجراحات", listOf("جراحة", "الجراحة العامة", "جراح عام")),
    Spec("جراحة أعصاب", "brain_surgery", "الجراحات", listOf("جراحة الأعصاب", "جراحة دماغ وأعصاب")),
    Spec("جراحة قلبية", "heart_surgery", "الجراحات", listOf("جراحة القلب", "جراحة قلب وصدر", "جراحة القلب والصدر")),
    Spec("جراحة عظمية", "bone_surgery", "الجراحات", listOf("جراحة العظام", "جراحة عظام", "جراحة العظام والمفاصل", "جراحة قدم")),
    Spec("جراحة عمود فقري", "spine", "الجراحات", listOf("جراحة العمود الفقري", "جراحة الظهر", "جراحة فقرية")),
    Spec("جراحة تجميل", "plastic", "الجراحات", listOf("تجميل", "جراحة التجميل", "تجميلية", "طب الحروق")),
    Spec("جراحة سمنة", "bariatric", "الجراحات", listOf("جراحة السمنة", "عمليات التنحيف", "تكميم المعدة")),
    Spec("جراحة عيون", "eye_surgery", "الجراحات", listOf("جراحة العيون", "جراحة العين", "ليزك")),
    Spec("جراحة أذن وأنف وحنجرة", "larynx", "الجراحات", listOf("جراحة الأنف والأذن والحنجرة", "جراحة أنف", "جراحة أذن")),
    Spec("جراحة غدد", "thyroid_surgery", "الجراحات", listOf("جراحة الغدد", "جراحة الغدة الدرقية", "جراحة الثدي")),
    Spec("جراحة هضمية", "stomach_surgery", "الجراحات", listOf("جراحة الجهاز الهضمي", "جراحة المعدة", "جراحة الكبد")),
    Spec("جراحة صدرية", "lung_surgery", "الجراحات", listOf("جراحة الصدر", "جراحة صدر", "جراحة الرئة")),
    Spec("جراحة أورام", "tumor_surgery", "الجراحات", listOf("جراحة الأورام", "جراحة سرطانية")),
    Spec("جراحة يد وترميم", "hand_surgery", "الجراحات", listOf("جراحة اليد", "جراحة الحروق", "جراحة ترميمية")),
    Spec("أورام", "tumor", "أورام وفحوصات وطوارئ", listOf("الأورام", "أمراض الأورام", "أورام وسرطان")),
    Spec("أشعة تشخيصية", "xray", "أورام وفحوصات وطوارئ", listOf("أشعة", "الأشعة", "اشعة", "تصوير شعاعي")),
    Spec("مخبر وتحاليل", "lab", "أورام وفحوصات وطوارئ", listOf("مخبر", "تحاليل", "مختبر", "تحاليل طبية")),
    Spec("طب الطوارئ", "ambulance", "أورام وفحوصات وطوارئ", listOf("طوارئ", "الطوارئ", "إسعاف")),
    Spec("تخدير وإنعاش", "anesthesia", "الجراحات", listOf("تخدير", "طب التخدير", "إنعاش", "عناية تخديرية")),
    Spec("طب الشيخوخة", "geriatrics", "الطب الوقائي والتخصصات الدقيقة", listOf("طب المسنين", "أمراض الشيخوخة")),
    Spec("طب مهني", "occupational", "الطب الوقائي والتخصصات الدقيقة", listOf("طب العمل", "الصحة المهنية")),
    Spec("طب وقائي وصحة عامة", "public_health", "الطب الوقائي والتخصصات الدقيقة", listOf("الصحة العامة", "الطب الوقائي", "طب المجتمع")),
    Spec("طب السفر", "travel_medicine", "الطب الوقائي والتخصصات الدقيقة", listOf("طب المسافرين")),
    Spec("طب شرعي", "forensic", "الطب الوقائي والتخصصات الدقيقة", listOf("الطب الشرعي")),
    Spec("طب تلطيفي", "palliative", "الطب الوقائي والتخصصات الدقيقة", listOf("الرعاية التلطيفية", "تسكين ورعاية")),
    Spec("طب الألم", "pain", "القلب والأعصاب والنفس", listOf("علاج الألم", "تدبير الألم")),
    Spec("طب النوم", "sleep", "القلب والأعصاب والنفس", listOf("اضطرابات النوم")),
    Spec("طب فيزيائي وإعادة تأهيل", "rehab", "العظام والتأهيل", listOf("طب التأهيل", "الطب الفيزيائي", "إعادة التأهيل")),
    Spec("طب الوراثة", "genetics", "الطب الوقائي والتخصصات الدقيقة", listOf("الوراثة الطبية", "أمراض وراثية")),
    Spec("أمراض استقلابية", "metabolic", "طب عام وباطني", listOf("اضطرابات الاستقلاب", "أمراض التمثيل الغذائي")),
    Spec("قلبية أطفال", "pediatric_cardiology", "الأطفال والنساء", listOf("طب قلب الأطفال", "أمراض قلب الأطفال")),
    Spec("أعصاب أطفال", "pediatric_neurology", "الأطفال والنساء", listOf("طب أعصاب الأطفال", "أمراض عصبية أطفال")),
    Spec("طب نفسي أطفال ومراهقين", "child_psych", "الأطفال والنساء", listOf("نفسية أطفال", "طب نفس الأطفال", "طب نفس المراهقين")),
    Spec("أورام أطفال", "pediatric_oncology", "الأطفال والنساء", listOf("سرطان الأطفال", "أورام الأطفال")),
    Spec("طب الأم والجنين", "maternal_fetal", "الأطفال والنساء", listOf("طب الجنين", "طب الأجنة", "طب الحمل عالي الخطورة")),
    Spec("جراحة الثدي", "breast_surgery", "الجراحات", listOf("جراحة أمراض الثدي", "جراحة أورام الثدي")),
    Spec("جراحة قولون ومستقيم", "colorectal", "الجراحات", listOf("جراحة القولون", "جراحة المستقيم", "جراحة الشرج")),
    Spec("جراحة زراعة أعضاء", "transplant", "الجراحات", listOf("زراعة أعضاء", "جراحة زراعة الكلى", "زراعة الكبد")),
    Spec("جراحة أوعية دموية", "vascular_surgery", "الجراحات", listOf("جراحة الأوعية", "جراحة الشرايين والأوردة")),
    Spec("أشعة تداخلية", "interventional_radiology", "التخصصات التشخيصية والمخبرية", listOf("التصوير التداخلي", "الأشعة العلاجية التداخلية")),
    Spec("طب نووي", "nuclear_medicine", "التخصصات التشخيصية والمخبرية", listOf("الطب النووي")),
    Spec("علم الأمراض", "pathology", "التخصصات التشخيصية والمخبرية", listOf("باثولوجيا", "علم الأمراض النسيجية")),
    Spec("طب مخبري", "clinical_pathology", "التخصصات التشخيصية والمخبرية", listOf("طب المختبر", "الطب المخبري")),
    Spec("علاج الأورام بالأشعة", "radiation_oncology", "أورام وفحوصات وطوارئ", listOf("العلاج الإشعاعي", "الأورام الإشعاعية"))
)

/** الأكثر طلباً — تظهر في الصفحة الرئيسية. */
val COMMON_SPECIALTIES: List<Spec> = listOf(
    "طب العيون", "طب الأسنان", "طب الأطفال", "نسائية وتوليد", "قلبية", "عظمية ومفاصل", "باطنية", "جلدية", "أنف وأذن وحنجرة", "أعصاب", "مسالك بولية", "جهاز هضمي", "طب عام", "طب نفسي", "جراحة عامة"
).mapNotNull { n -> SPECIALTIES.firstOrNull { it.name == n } }

private fun norm(s: String): String {
    var t = s.trim().lowercase()
    t = t.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
        .replace("ة", "ه").replace("ى", "ي").replace(" ", "")
    return t
}

/** يطابق نصاً (قديم/حر/معتمد) مع تخصص معتمد، أو null. */
fun matchSpecialty(text: String): Spec? {
    val n = norm(text)
    if (n.length < 2) return null
    SPECIALTIES.firstOrNull { norm(it.name) == n || it.aliases.any { a -> norm(a) == n } }?.let { return it }
    return null
}

/** كل القيم النصية التي قد تكون محفوظة عند أطباء لهذا التخصص (للبحث في قاعدة البيانات، حد أقصى 30). */
fun specVariants(s: Spec): List<String> =
    (listOf(s.name) + s.aliases).distinct().take(30)

@Composable
fun AllSpecialtiesScreen(
    onBack: () -> Unit,
    onAppointments: () -> Unit,
    onProfile: () -> Unit,
    onPick: (String) -> Unit
) {
    var q by remember { mutableStateOf("") }
    val nq = norm(q)
    val shown = if (nq.isEmpty()) SPECIALTIES
        else SPECIALTIES.filter { norm(it.name).contains(nq) || it.aliases.any { a -> norm(a).contains(nq) } }

    Column(
        Modifier.fillMaxSize()
            .background(Brush.verticalGradient(listOf(Color(0xFF020817), Color(0xFF06142A), Color(0xFF020817))))
    ) {
        Column(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp)) {
            Row(
                Modifier.fillMaxWidth().padding(top = 2.dp, bottom = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.End) {
                    Text(
                        "التخصصات الطبية",
                        color = Color(0xFFF7FAFF),
                        fontSize = 22.sp,
                        fontWeight = FontWeight.ExtraBold,
                        textAlign = TextAlign.End
                    )
                    Text(
                        if (nq.isEmpty()) "اكتشف التخصص المناسب لك" else "${shown.size} نتيجة بحث",
                        color = Color(0xFF32C9FF),
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                        textAlign = TextAlign.End
                    )
                }
                SpecialtyHeroArt(Modifier.width(170.dp).height(112.dp))
            }
            Row(
                Modifier.fillMaxWidth()
                    .height(50.dp)
                    .background(
                        Brush.horizontalGradient(listOf(Color(0xFF061329), Color(0xFF10294A), Color(0xFF061329))),
                        RoundedCornerShape(28.dp)
                    )
                    .border(
                        1.4.dp,
                        Brush.horizontalGradient(listOf(Color(0xFF246FC0), Color(0xFF72DFFF), Color(0xFF7658D9))),
                        RoundedCornerShape(28.dp)
                    )
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Filled.Search, contentDescription = null, tint = Color(0xFFB8D9FF), modifier = Modifier.size(25.dp))
                Spacer(Modifier.width(10.dp))
                BasicTextField(
                    value = q,
                    onValueChange = { q = it },
                    singleLine = true,
                    textStyle = TextStyle(
                        color = Color(0xFFF2F7FF),
                        fontSize = 15.sp,
                        textAlign = TextAlign.End
                    ),
                    cursorBrush = SolidColor(Color(0xFF49CFFF)),
                    decorationBox = { innerTextField ->
                        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) {
                            if (q.isEmpty()) {
                                Text(
                                    "ابحث عن تخصص طبي...",
                                    color = Color(0xFFB7C7DC),
                                    fontSize = 15.sp,
                                    textAlign = TextAlign.End
                                )
                            }
                            innerTextField()
                        }
                    },
                    modifier = Modifier.weight(1f)
                )
            }
            Spacer(Modifier.height(8.dp))
            if (shown.isEmpty()) {
                Text(
                    "ما لقينا تخصص بهذا الاسم. جرّب كلمة ثانية",
                    color = Color(0xFFB8C7DA),
                    modifier = Modifier.fillMaxWidth().padding(16.dp),
                    textAlign = TextAlign.Center
                )
            }
            LazyColumn(
                modifier = Modifier.weight(1f).fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(7.dp),
                contentPadding = PaddingValues(top = 2.dp, bottom = 14.dp)
            ) {
                val groups = if (nq.isEmpty()) SPEC_GROUPS else listOf("")
                groups.forEach { g ->
                    val list = if (nq.isEmpty()) shown.filter { it.group == g } else shown
                    if (list.isNotEmpty()) {
                        if (g.isNotEmpty()) item(key = "group_$g") {
                            Row(
                                Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 5.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(9.dp)
                            ) {
                                Box(Modifier.weight(1f).height(2.dp).background(Brush.horizontalGradient(listOf(Color.Transparent, Color(0xFF4A6DFF), Color(0xFFB44BFF)))))
                                Text(g, color = Color.White, fontWeight = FontWeight.ExtraBold, fontSize = 17.sp)
                                Box(Modifier.width(24.dp).height(2.dp).background(Brush.horizontalGradient(listOf(Color(0xFF24CFFF), Color(0xFF8A5CFF))), RoundedCornerShape(4.dp)))
                            }
                        }
                        items(list.chunked(3)) { row ->
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                row.forEach { s -> SpecTile(s, Modifier.weight(1f)) { onPick(s.name) } }
                                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
                            }
                        }
                    }
                }
            }
        }
        Column(Modifier.fillMaxWidth()) {
            Box(
                Modifier.fillMaxWidth().height(2.dp)
                    .background(
                        Brush.horizontalGradient(
                            listOf(Color.Transparent, Color(0xFF247CFF), Color(0xFF39DFFF), Color(0xFF8A58FF), Color.Transparent)
                        )
                    )
            )
            Row(
            Modifier.fillMaxWidth()
                .background(
                    Brush.verticalGradient(listOf(Color(0xFF0B1C35), Color(0xFF061225))),
                    RoundedCornerShape(topStart = 25.dp, topEnd = 25.dp)
                )
                .border(1.dp, Color(0xFF183D66), RoundedCornerShape(topStart = 25.dp, topEnd = 25.dp))
                .navigationBarsPadding()
                .padding(horizontal = 7.dp, vertical = 7.dp),
            horizontalArrangement = Arrangement.SpaceAround,
            verticalAlignment = Alignment.CenterVertically
        ) {
            SpecialtyNavItem(Icons.Filled.MedicalServices, "التخصصات", false, Modifier.weight(1f)) { }
            SpecialtyNavItem(Icons.Filled.Home, "الرئيسية", true, Modifier.weight(1f), onBack)
            SpecialtyNavItem(Icons.Filled.CalendarMonth, "مواعيدي", false, Modifier.weight(1f), onAppointments)
            SpecialtyNavItem(Icons.Filled.Person, "حسابي", false, Modifier.weight(1f), onProfile)
            }
        }
    }
}

@Composable
private fun SpecialtyNavItem(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    selected: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    Column(
        modifier.clickable(onClick = onClick).padding(vertical = 3.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        Icon(
            icon,
            contentDescription = label,
            tint = if (selected) Color(0xFF34CFFF) else Color(0xFFB6C7DB),
            modifier = Modifier.size(27.dp)
        )
        Text(
            label,
            color = if (selected) Color(0xFF35CFFF) else Color(0xFFD4DFEF),
            fontSize = 11.sp,
            fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.Medium
        )
    }
}

@Composable
fun SpecTile(s: Spec, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier.padding(vertical = 3.dp).clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(0.dp)
    ) {
        Box(
            Modifier.fillMaxWidth()
                .aspectRatio(1.32f)
                .shadow(
                    elevation = 11.dp,
                    shape = RoundedCornerShape(20.dp),
                    ambientColor = Color(0xFF168EFF),
                    spotColor = Color(0xFF8A4DFF)
                )
                .background(
                    Brush.linearGradient(listOf(Color(0xFF102B4A), Color(0xFF061329), Color(0xFF101A3B))),
                    RoundedCornerShape(20.dp)
                )
                .border(
                    1.5.dp,
                    Brush.sweepGradient(listOf(Color(0xFF66E8FF), Color(0xFF267EFF), Color(0xFFB45DFF), Color(0xFF66E8FF))),
                    RoundedCornerShape(20.dp)
                ),
            contentAlignment = Alignment.Center
        ) {
            Box(
                Modifier.fillMaxSize().padding(2.dp)
                    .background(
                        Brush.radialGradient(
                            listOf(Color(0x7742BFFF), Color(0x332D4D91), Color(0x00152D58))
                        ),
                        RoundedCornerShape(17.dp)
                    ),
                contentAlignment = Alignment.Center
            ) {
                SpecImage(s, 88.dp)
            }
        }
        Box(
            Modifier.fillMaxWidth().offset(y = (-1).dp)
                .background(
                    Brush.horizontalGradient(listOf(Color(0xFF07172D), Color(0xFF15385E), Color(0xFF07172D))),
                    RoundedCornerShape(bottomStart = 17.dp, bottomEnd = 17.dp, topStart = 9.dp, topEnd = 9.dp)
                )
                .border(
                    1.dp,
                    Brush.horizontalGradient(listOf(Color(0xFF246DB5), Color(0xFF70CFFF), Color(0xFF246DB5))),
                    RoundedCornerShape(bottomStart = 17.dp, bottomEnd = 17.dp, topStart = 9.dp, topEnd = 9.dp)
                )
                .padding(horizontal = 2.dp, vertical = 6.dp),
            contentAlignment = Alignment.Center
        ) {
            Text(
                s.name,
                color = Color(0xFFF7FAFF),
                fontSize = 11.sp,
                lineHeight = 13.sp,
                fontWeight = FontWeight.ExtraBold,
                textAlign = TextAlign.Center,
                maxLines = 2
            )
        }
    }
}

@Composable
private fun SpecialtyHeroArt(modifier: Modifier = Modifier) {
    Image(
        painter = painterResource(id = R.drawable.sehati_specialties_hero),
        contentDescription = "قلب طبي مضيء مع سماعة",
        modifier = modifier,
        contentScale = ContentScale.Fit
    )
}

/** حقل اختيار تخصص من القائمة المعتمدة (نافذة اختيار). */
@Composable
fun SpecialtyPicker(value: String, onPick: (String) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Column(
        Modifier.fillMaxWidth()
            .background(BCard, RoundedCornerShape(12.dp))
            .border(1.dp, BLine, RoundedCornerShape(12.dp))
            .clickable { open = true }
            .padding(14.dp)
    ) {
        Text("التخصص (اختر من القائمة)", color = BMuted, fontSize = 12.sp)
        Text(if (value.isBlank()) "اضغط للاختيار" else value, color = BText, fontSize = 16.sp, fontWeight = FontWeight.Bold)
    }
    if (open) {
        AlertDialog(
            onDismissRequest = { open = false },
            confirmButton = { TextButton(onClick = { open = false }) { Text("إغلاق", color = BRed) } },
            title = { Text("اختر تخصصك") },
            text = {
                LazyColumn {
                    items(SPECIALTIES) { s ->
                        Row(
                            Modifier.fillMaxWidth().clickable { onPick(s.name); open = false }.padding(vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            SpecImage(s, 34.dp)
                            Text(s.name, fontWeight = if (s.name == value) FontWeight.Bold else FontWeight.Normal)
                        }
                    }
                }
            }
        )
    }
}
