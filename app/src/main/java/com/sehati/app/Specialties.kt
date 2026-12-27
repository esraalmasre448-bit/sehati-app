package com.sehati.app

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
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
    var selectedFilter by remember { mutableStateOf("جميع التخصصات") }
    val nq = norm(q)
    val commonNames = remember { COMMON_SPECIALTIES.map { it.name }.toSet() }
    val shown = SPECIALTIES.filter { spec ->
        val matchesQuery = nq.isEmpty() ||
            norm(spec.name).contains(nq) ||
            spec.aliases.any { norm(it).contains(nq) }
        val matchesFilter = when (selectedFilter) {
            "جميع التخصصات" -> true
            "الأكثر طلباً" -> spec.name in commonNames
            else -> spec.group == selectedFilter
        }
        matchesQuery && matchesFilter
    }
    val filters = listOf("جميع التخصصات", "الأكثر طلباً") + SPEC_GROUPS

    Column(
        Modifier.fillMaxSize().background(Color(0xFFF8F7FC))
    ) {
        Column(
            Modifier.weight(1f).fillMaxWidth().padding(horizontal = 16.dp)
        ) {
            Row(
                Modifier.fillMaxWidth().padding(top = 10.dp, bottom = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(
                        "طريق صحتي",
                        color = Color(0xFF493078),
                        fontSize = 25.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Text(
                        "معاً... نحو صحة أفضل",
                        color = Color(0xFF777184),
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Medium
                    )
                }
            }

            Row(
                Modifier.fillMaxWidth()
                    .height(148.dp)
                    .shadow(5.dp, RoundedCornerShape(26.dp))
                    .background(
                        Brush.horizontalGradient(
                            listOf(Color(0xFF4169E1), Color(0xFF713FC1))
                        ),
                        RoundedCornerShape(26.dp)
                    )
                    .padding(horizontal = 18.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Column(
                    Modifier.weight(1f),
                    horizontalAlignment = Alignment.End,
                    verticalArrangement = Arrangement.Center
                ) {
                    Text(
                        "التخصصات الطبية",
                        color = Color.White,
                        fontSize = 24.sp,
                        fontWeight = FontWeight.ExtraBold,
                        textAlign = TextAlign.End
                    )
                    Spacer(Modifier.height(7.dp))
                    Text(
                        "اختر التخصص الذي تحتاجه",
                        color = Color(0xFFF1EAFE),
                        fontSize = 16.sp,
                        fontWeight = FontWeight.SemiBold,
                        textAlign = TextAlign.End
                    )
                }
                SpecialtyHeroArt(Modifier.width(118.dp).height(88.dp))
            }

            Spacer(Modifier.height(16.dp))

            Row(
                Modifier.fillMaxWidth()
                    .height(56.dp)
                    .shadow(2.dp, CircleShape)
                    .background(Color.White, CircleShape)
                    .border(1.dp, Color(0xFFE5E1EC), CircleShape)
                    .padding(horizontal = 17.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    Icons.Filled.Search,
                    contentDescription = "بحث",
                    tint = Color(0xFF7041B8),
                    modifier = Modifier.size(25.dp)
                )
                Spacer(Modifier.width(10.dp))
                BasicTextField(
                    value = q,
                    onValueChange = { q = it },
                    singleLine = true,
                    textStyle = TextStyle(
                        color = Color(0xFF302B3B),
                        fontSize = 16.sp,
                        textAlign = TextAlign.End
                    ),
                    cursorBrush = SolidColor(Color(0xFF7041B8)),
                    decorationBox = { innerTextField ->
                        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) {
                            if (q.isEmpty()) {
                                Text(
                                    "البحث عن التخصص ...",
                                    color = Color(0xFF8C8795),
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Medium
                                )
                            }
                            innerTextField()
                        }
                    },
                    modifier = Modifier.weight(1f)
                )
            }

            Spacer(Modifier.height(14.dp))

            LazyRow(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(9.dp),
                contentPadding = PaddingValues(horizontal = 2.dp, vertical = 2.dp)
            ) {
                items(filters) { filter ->
                    val selected = selectedFilter == filter
                    Box(
                        Modifier
                            .background(
                                if (selected) Color(0xFF7041BC) else Color.White,
                                CircleShape
                            )
                            .border(
                                1.dp,
                                if (selected) Color(0xFF7041BC) else Color(0xFFE5E1EC),
                                CircleShape
                            )
                            .clickable { selectedFilter = filter }
                            .padding(horizontal = 17.dp, vertical = 10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            filter,
                            color = if (selected) Color.White else Color(0xFF514B5D),
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1
                        )
                    }
                }
            }

            Spacer(Modifier.height(13.dp))

            if (shown.isEmpty()) {
                Text(
                    "ما لقينا تخصص بهذا الاسم. جرّب كلمة ثانية",
                    color = Color(0xFF777184),
                    modifier = Modifier.fillMaxWidth().padding(16.dp),
                    textAlign = TextAlign.Center
                )
            }

            LazyColumn(
                modifier = Modifier.weight(1f).fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(10.dp),
                contentPadding = PaddingValues(top = 2.dp, bottom = 14.dp)
            ) {
                items(shown.chunked(3)) { row ->
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(9.dp)
                    ) {
                        row.forEach { spec ->
                            SpecTile(spec, Modifier.weight(1f)) { onPick(spec.name) }
                        }
                        repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }
        }

        Row(
            Modifier.fillMaxWidth()
                .background(Color.White)
                .navigationBarsPadding()
                .padding(horizontal = 8.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.SpaceAround,
            verticalAlignment = Alignment.CenterVertically
        ) {
            SpecialtyNavItem(Icons.Filled.Person, "حسابي", false, Modifier.weight(1f), onProfile)
            SpecialtyNavItem(Icons.Filled.CalendarMonth, "مواعيدي", false, Modifier.weight(1f), onAppointments)
            SpecialtyNavItem(Icons.Filled.Home, "الرئيسية", false, Modifier.weight(1f), onBack)
            SpecialtyNavItem(Icons.Filled.GridView, "التخصصات", true, Modifier.weight(1f)) { }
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
            tint = if (selected) Color(0xFF7041BC) else Color(0xFF96919F),
            modifier = Modifier.size(27.dp)
        )
        Text(
            label,
            color = if (selected) Color(0xFF7041BC) else Color(0xFF96919F),
            fontSize = 11.sp,
            fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.Medium
        )
    }
}

@Composable
fun SpecTile(s: Spec, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Row(
        modifier
            .height(72.dp)
            .shadow(3.dp, RoundedCornerShape(19.dp))
            .background(Color.White, RoundedCornerShape(19.dp))
            .border(1.dp, Color(0xFFECE9F1), RoundedCornerShape(19.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 5.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        SpecImage(s, 46.dp)
        Spacer(Modifier.width(2.dp))
        Text(
            s.name,
            modifier = Modifier.weight(1f),
            color = Color(0xFF332E3B),
            fontSize = 12.sp,
            lineHeight = 14.sp,
            fontWeight = FontWeight.Bold,
            textAlign = TextAlign.End,
            maxLines = 2
        )
        Spacer(Modifier.width(2.dp))
        Box(
            Modifier.size(21.dp).background(Color(0xFF7041BC), CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                Icons.Filled.ChevronRight,
                contentDescription = "اختيار ${s.name}",
                tint = Color.White,
                modifier = Modifier.size(17.dp)
            )
        }
    }
}

@Composable
private fun SpecialtyHeroArt(modifier: Modifier = Modifier) {
    // Keep this header illustration vector-backed: it must not depend on a JPEG
    // being decoded as BitmapDrawable at runtime.
    Image(
        painter = painterResource(id = R.drawable.specialties_hero),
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
