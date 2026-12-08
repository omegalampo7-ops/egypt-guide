package com.egyptguide

import android.app.Activity
import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

/**
 * The terms and the privacy notice. The legal study's final wording replaces these two strings and
 * the version below moves with it: a new version means everyone is asked again.
 */
const val TERMS_VERSION = "2026-12-07-legal-v1"
const val TERMS_SUPPORT_EMAIL = "omegasong9@gmail.com"
// The public copy of the terms, served without a sign-in, and the same link the store listing and the
// data-deletion entry use. The gate and the settings both open this one, never a private file.
const val PUBLIC_TERMS_URL = "https://omegalampo7-ops.github.io/egypt-guide/terms.html"

// Copied word for word from the legal document the owner delivered. It is here, in the app, and it is
// the same text the gate shows and the links open. A new version of the document means a new version
// string above, and everyone is asked again.
const val TERMS_TEXT_AR = """شروط الاستخدام

النسخة 1.0 — سارية من ٧ ديسمبر ٢٠٢٦. استخدامك للتطبيق معناه إنك موافق على الشروط دي.

بند ١: مين إحنا

«مرشد مصر» تطبيق أندرويد بيوصّل السايح بمرشدين سياحيين مصريين مرخّصين. التطبيق بيشغّله «مرشد مصر»، وبنقول عليه «إحنا».

للتواصل: omegasong9@gmail.com

إحنا مش شركة سياحية، ومش منظمين رحلات، ومش طرف في أي اتفاق بينك وبين المرشد.

بند ٢: إيه التطبيق وإيه اللي هو مش

- بيعرض مرشدين مرخّصين، وبيوصل السايح بواحد منهم.
- السايح بيبعت طلب حجز: المدينة، التاريخ، عدد الأيام، عدد الأفراد.
- المرشد بيقبل أو يعتذر. رقم تليفونه بيظهر للسايح بعد القبول بس.
- الدفع كاش بين السايح والمرشد. إحنا مش بنحصّل ومش بنستلم فلوس.
- إحنا مش ضامنين جودة الشغل ولا سلوك أي طرف، ومش مسؤولين عن اتفاق أو خلاف بينهم، في حدود اللي القانون المصري بيسمح بيه.
- الخريطة والأماكن من OpenStreetMap، ومش بيانات رسمية.

بند ٣: مين يقدر يستخدم

- لازم يكون عندك ١٨ سنة أو أكتر.
- المرشد لازم يكون مصري، وعنده ترخيص ساري من وزارة السياحة والآثار، ومقيّد في نقابة المرشدين السياحيين.
- لو المرشد فقد ترخيصه أو اتوقف، لازم يبلّغنا، وإحنا بنشيل حسابه من العرض.

بند ٤: تسجيل المرشد والتحقق

- البيانات اللي بتدخلها لازم تكون صحيحة وبتاعتك: الاسم، المدينة، اللغات، السعر، النبذة، رقم الرخصة، وجهة إصدارها، وصورتك الشخصية.
- إحنا بنراجع كل طلب تسجيل قبل ما يظهر. وبنقدر نرفض أو نوقف أي حساب.
- مش بنطلب ولا بنخزن صور بطاقة الرقم القومي ولا صور الرخصة. بنتحقق من رقم الرخصة من السجل الرسمي، ونسجل إننا تحققنا وامتى.
- إنت مسؤول إن رخصتك سارية طول فترة ظهورك.
- بنقدر نطلب تحديث الرخصة أو مستندات إضافية في أي وقت.

بند ٥: الحجز

- الطلب مش حجز مؤكد. الحجز بيتم لما المرشد يقبل.
- بعد القبول، السايح بيشوف رقم المرشد، والمرشد بيشوف رقم السايح.
- أي تعديل في الموعد بالاتفاق بينهم، وبنحاول نسجله في التطبيق.
- لو المرشد اعتذر، الطلب بيقفل ومفيش أي التزام على حد.

بند ٦: السعر والدفع

- المرشد بيحدد سعره لليوم. السعر الظاهر تقديري، والاتفاق النهائي بينه وبين السايح.
- الدفع كاش. إحنا مش بناخد عمولة دلوقتي، ولو ده اتغير هنعلن قبلها في التطبيق.
- ممنوع على المرشد ياخد عمولة من محلات أو تجار، وده محظور في قانون المرشدين نفسه.

بند ٧: الإلغاء والرجوع

- قبل قبول المرشد: تقدر تلغي من غير أي التزام.
- بعد القبول: بلّغ الطرف التاني من التطبيق في أقرب وقت.
- قانون حماية المستهلك بيديك حق الرجوع في التعاقد عن بعد في ١٤ يوم من التعاقد، لو الخدمة ما اتنفذتش. لو اتنفذت بالكامل، الحق بيسقط.
- أي مبلغ مدفوع بيرجعه المرشد مباشرة، لأن إحنا مش بنستلم فلوس.

بند ٨: اللي ممنوع

- انتحال شخصية حد، أو استخدام رخصة مش بتاعتك.
- تقييمات مزيفة، أو تقييم من غير رحلة حقيقية.
- إساءة أو تحرش أو تهديد أو تمييز.
- عرض خدماتك على السايح قبل ما يقبل الطلب، أو محاولة تلفّ على عمولة من برّه.
- أي استخدام مخالف للقانون المصري.

بند ٩: المحتوى والتقييمات

- المحتوى اللي بتكتبه لازم يكون حقيقي ومش مخالف للقانون.
- بتدينا حق عرضه في التطبيق بس، وممكن نشيله لو خالف الشروط.
- المراجعة بتتكتب بعد رحلة مكتملة بس.
- بنقدر نصحح أو نشيل محتوى فيه بيانات شخصية لحد تاني.

بند ١٠: الشكاوي

الشكوى من داخل التطبيق أو على omegasong9@gmail.com، واكتب اسمك، رقم الحجز، واللي حصل.

بنرد في ٧ أيام عمل، وبناخد إجراء لو ثبتت المخالفة: تنبيه، أو إيقاف، أو شيل الحساب.

برّه التطبيق: جهاز حماية المستهلك على 19588 أو info@cpa.gov.eg، ومركز حماية البيانات الشخصية لمواضيع الخصوصية.

بند ١١: حدود المسؤولية

- إحنا مش مسؤولين عن أفعال المرشد أو السايح، ولا عن خسارة أو إصابة أو ضرر بيحصل في الرحلة، في حدود القانون.
- مفيش بند هنا بيقلل من حقوقك اللي قانون حماية المستهلك بيديهالك. أي بند كده باطل.
- بنعمل اللي نقدر عليه في التحقق، لكن التحقق مش ضمان.

بند ١٢: التعديلات

لو غيرنا الشروط، هننشر نسخة جديدة برقم وتاريخ، وهنطلب موافقتك تاني قبل ما تستخدم التطبيق. الموافقة القديمة بتفضل محفوظة عندنا.

بند ١٣: القانون والمحاكم

القانون المصري هو اللي بيحكم الشروط دي. المحاكم المصرية هي المختصة بأي نزاع.

آخر تحديث: ٧ ديسمبر ٢٠٢٦. الإصدار ١.٠.

الجهة المسؤولة: التطبيق بيشغّله «مرشد مصر». للتواصل: omegasong9@gmail.com، وخدمة العملاء إيميل بس."""

const val PRIVACY_TEXT_AR = """سياسة الخصوصية

النسخة 1.0 — سارية من ٧ ديسمبر ٢٠٢٦.

بند ١: مين المسؤول عن بياناتك

المسؤول عن بياناتك هو «مرشد مصر»، وبنقول عليه «إحنا». للتواصل في أي طلب متعلق ببياناتك على omegasong9@gmail.com

بند ٢: إيه اللي بنجمعه وليه

- بيانات السايح: الاسم، رقم التليفون، وتفاصيل الحجز. الغرض: توصيلك بالمرشد وإدارة الحجز.
- مفتاح الجهاز: رقم عشوائي على تليفونك بدل حساب، عشان تلاقي حجوزاتك.
- بيانات المرشد: الاسم، المدينة، اللغات، السعر، النبذة، الصورة، رقم الرخصة، وجهة الإصدار، وحالة التحقق وتاريخه. الغرض: التحقق والعرض.
- فيديو تعريفي ومراجع، لو المرشد حب يضيفهم. الغرض: طمأنة السايح.
- مفيش صور بطاقة رقم قومي ولا صور رخصة بتتخزن عندنا خالص.
- التقييمات والمحتوى اللي بتكتبه، والشكاوي، وطلبات إضافة الأماكن.
- بيانات الإعلانات من Google AdMob، زي معرّف الإعلان ومعلومات الجهاز.
- عدّاد تثبيت مجمّع، من غير أي هوية.
- بلاطات الخريطة من OpenFreeMap: السيرفر بيشوف عنوان الإنترنت بتاعك، وإحنا مش بنخزنه.

الأساس القانوني: تنفيذ الخدمة اللي طلبتها، وموافقتك الصريحة على جمع البيانات ونقلها خارج مصر.

بند ٣: مين يشوف إيه

- العام: اسم المرشد، مدينته، لغاته، سعره، صورته، تقييمه، شارات التحقق، ورقم رخصته.
- المرشد: طلب الحجز بتاعك وتفاصيل الرحلة، ورقمك بعد ما يقبل.
- السايح: رقم المرشد بعد القبول.
- إحنا: كل حاجة، للمراجعة والشكاوي، وبأقل عدد ممكن من الناس.
- محدش بياخد بياناتك مقابل فلوس، ومش بنبيعها.

بند ٤: رقم المرشد إمتى بيظهر

رقم المرشد مخفي عن السايح لحد ما المرشد يقبل الطلب. لو اعتذر، الرقم مبيظهرش. والمرشد بيشوف رقم السايح بعد القبول عشان يتفقوا على التفاصيل.

بند ٥: مين بنشارك معاه

- Supabase: استضافة قاعدة البيانات، وسيرفراتها برّه مصر.
- Google AdMob: الإعلانات.
- OpenFreeMap: بلاطات الخريطة.
- Google ML Kit: الترجمة بتحصل على الجهاز، والنص مش بيتبعت. بس أول مرة بينزّل موديلات الترجمة من سيرفرات جوجل، فالطلب بيوصل جوجل.
- GitHub: بنسأل api.github.com لو فيه إصدار أحدث، وبنحمّل التحديث من إصدارات الريبو، فGitHub بيشوف عنوان الإنترنت بتاع جهازك وإصدار التطبيق.
- صفحات بتفتح في المتصفح ومفيش حاجة بتتبعتلها من التطبيق: صفحة الشروط، قناة يوتيوب، وبحث ويكيبيديا.
- بنشارك كمان لو القانون طلب ده أو فيه أمر قضائي.

بند ٦: نقل البيانات خارج مصر

قاعدة البيانات على Supabase برّه مصر، وده معناه إن بياناتك بتتنقل وتتخزن خارج مصر. عشان كده بناخد موافقتك على النقل، وإحنا ملزمين بتصريح نقل بيانات عبر الحدود من المركز.

بند ٧: مدة الاحتفاظ

- طلب مرفوض أو ملغي: ٦ شهور.
- حجز مكتمل: ٣ سنين، للنزاعات والمحاسبة.
- فيديو التعريف والمراجع: طول ما الحساب شغال وزائد سنة، و٣٠ يوم لو الطلب اترفض.
- شكاوي: سنتين. طلبات إضافة أماكن: سنة.
- مراجعات: طول ما الحساب موجود، وممكن تشيلها بنفسك.
- بعد المدة بنمحو البيانات أو بنخليها مجهولة الهوية.

بند ٨: حقوقك

- تعرف إيه البيانات اللي عندنا وتشوفها.
- تصحح أو تعدل أو تحذف.
- تسحب موافقتك في أي وقت.
- تعترض على المعالجة أو تخصصها في نطاق معين.
- تعرف لو حصل خرق لبياناتك.
- بنرد على طلبك في ٦ أيام عمل، وطلب الحذف من جوه التطبيق أو على omegasong9@gmail.com، وبننفذه في ٣٠ يوم.

بند ٩: الأمان

كل الاتصالات مشفرة، والوصول لسجل التحقق محدود. لو حصل خرق، بنبلّغ المركز في ٧٢ ساعة، وبنبلّغك في ٣ أيام عمل.

بند ١٠: الأطفال

التطبيق لـ ١٨ سنة أو أكتر. لو عرفنا إن فيه بيانات لطفل، بنحذفها.

بند ١١: الإعلانات

بنستخدم Google AdMob، وGoogle ممكن تستخدم معرّف الإعلان عشان تعرض إعلانات. تقدر تقفل الإعلانات المخصصة من إعدادات تليفونك.

بند ١٢: التغييرات والشكاوي

لو غيرنا السياسة، هننشر نسخة جديدة برقم وتاريخ، وهنطلب موافقتك تاني لو التغيير مهم.

لو مش راضي عن ردنا، تقدر تشتكي لمركز حماية البيانات الشخصية على pdpc.gov.eg.

آخر تحديث: ٧ ديسمبر ٢٠٢٦. الإصدار ١.٠."""

const val TERMS_TEXT_EN = """Terms of Use

Version 1.0 - in force from 7 December 2026. Using the app means you agree to these terms.

Article 1: Who we are

"Egypt Guide" (مرشد مصر) is an Android app that connects a tourist with licensed Egyptian tour guides. The app is operated by "Egypt Guide", and we call it "we" and "us".

Contact: omegasong9@gmail.com

We are not a travel company, we do not organise trips, and we are not a party to any agreement between you and a guide.

Article 2: What the app is and is not

- It shows licensed guides, and it connects a tourist with one of them.
- The tourist sends a booking request: city, date, number of days, number of people.
- The guide accepts or declines. Their phone number appears to the tourist only after acceptance.
- Payment is cash between the tourist and the guide. We do not collect and do not receive money.
- We do not guarantee the quality of work or the conduct of either party, and we are not responsible for an agreement or a dispute between them, within what Egyptian law allows.
- The map and the places come from OpenStreetMap, and they are not official data.

Article 3: Who can use it

- You must be 18 or older.
- A guide must be Egyptian, must hold a valid licence from the Ministry of Tourism and Antiquities, and must be registered with the Egyptian Tour Guides Syndicate.
- If a guide loses their licence or is suspended, they must tell us, and we remove their account from display.

Article 4: Guide registration and verification

- The data you enter must be correct and your own: name, city, languages, price, bio, licence number, where it was issued, and your photo.
- We review every registration request before it appears. We can refuse or suspend any account.
- We do not ask for and do not store photos of national ID cards or licence photos. We verify the licence number against the official record, and we record that we verified it and when.
- You are responsible for keeping your licence valid for as long as you appear.
- We can ask for a licence update or extra documents at any time.

Article 5: Booking

- A request is not a confirmed booking. The booking happens when the guide accepts.
- After acceptance, the tourist sees the guide's number, and the guide sees the tourist's number.
- Any change to the date is by agreement between them, and we try to record it in the app.
- If the guide declines, the request closes and no one has any obligation.

Article 6: Price and payment

- The guide sets their price per day. The price shown is an estimate, and the final agreement is between them and the tourist.
- Payment is cash. We take no commission at the moment, and if that changes we will announce it in the app first.
- A guide is forbidden to take commission from shops or traders, and that is prohibited in the guides' law itself.

Article 7: Cancellation and withdrawal

- Before the guide accepts: you can cancel with no obligation.
- After acceptance: tell the other party from inside the app as soon as possible.
- The consumer protection law gives you the right to withdraw from a distance contract within 14 days of contracting, if the service has not been performed. If it has been fully performed, the right falls away.
- Any amount paid is refunded by the guide directly, because we do not receive money.

Article 8: What is forbidden

- Impersonating anyone, or using a licence that is not yours.
- Fake reviews, or a review without a real trip.
- Abuse, harassment, threats or discrimination.
- Offering your services to the tourist before they accept the request, or trying to take commission around the app.
- Any use that breaks Egyptian law.

Article 9: Content and reviews

- The content you write must be true and must not break the law.
- You give us the right to display it in the app only, and we may remove it if it breaks the terms.
- A review can only be written after a completed trip.
- We can correct or remove content that contains another person's personal data.

Article 10: Complaints

A complaint is made from inside the app or at omegasong9@gmail.com, and you write your name, the booking number, and what happened.

We reply within 7 working days, and we take action if the breach is established: a warning, a suspension, or removing the account.

Outside the app: the Consumer Protection Agency on 19588 or info@cpa.gov.eg, and the Personal Data Protection Centre for privacy matters.

Article 11: Limits of responsibility

- We are not responsible for the actions of a guide or a tourist, nor for a loss, injury or damage that happens on the trip, within the limits of the law.
- No clause here reduces your rights under the consumer protection law. Any such clause is void.
- We do what we can on verification, but verification is not a guarantee.

Article 12: Changes

If we change the terms, we publish a new version with a number and a date, and we ask for your agreement again before you use the app. The old agreement stays recorded with us.

Article 13: Law and courts

Egyptian law governs these terms. The Egyptian courts have jurisdiction over any dispute.

Last updated: 7 December 2026. Version 1.0.

Responsible party: the app is operated by "Egypt Guide". Contact: omegasong9@gmail.com, and customer service is email only."""

const val PRIVACY_TEXT_EN = """Privacy Policy

Version 1.0 - in force from 7 December 2026.

Article 1: Who is responsible for your data

The party responsible for your data is "Egypt Guide" (مرشد مصر), and we call it "we" and "us". For any request about your data, contact omegasong9@gmail.com

Article 2: What we collect and why

- Tourist data: name, phone number, and booking details. Purpose: to connect you with the guide and to manage the booking.
- Device key: a random number on your phone instead of an account, so you can find your bookings.
- Guide data: name, city, languages, price, bio, photo, licence number, place of issue, and verification status and date. Purpose: verification and display.
- An intro video and references, if the guide wants to add them. Purpose: to reassure the tourist.
- No national ID card photos and no licence photos are stored with us at all.
- Reviews and content you write, complaints, and place requests.
- Advertising data from Google AdMob, such as the advertising identifier and device information.
- An aggregate install counter, with no identity.
- Map tiles from OpenFreeMap: the server sees your internet address, and we do not store it.

Legal basis: performing the service you asked for, and your explicit consent to collecting data and transferring it outside Egypt.

Article 3: Who sees what

- Public: the guide's name, city, languages, price, photo, rating, verification badges, and licence number.
- Guide: your booking request and trip details, and your number after they accept.
- Tourist: the guide's number after acceptance.
- Us: everything, for review and complaints, and with the fewest people possible.
- No one gets your data for money, and we do not sell it.

Article 4: When the guide's number appears

The guide's number is hidden from the tourist until the guide accepts the request. If they decline, the number does not appear. The guide sees the tourist's number after acceptance so they can agree the details.

Article 5: Who we share with

- Supabase: database hosting, and its servers are outside Egypt.
- Google AdMob: advertising.
- OpenFreeMap: map tiles.
- Google ML Kit: translation happens on the device, and the text is not sent. But the first time it downloads the translation models from Google servers, so the request reaches Google.
- GitHub: we ask api.github.com whether there is a newer version, and we download the update from the repository releases, so GitHub sees your device's internet address and the app version.
- Pages that open in the browser, with nothing sent to them from the app: the terms page, the YouTube channel, and Wikipedia search.
- We also share if the law requires it or there is a court order.

Article 6: Transfer of data outside Egypt

The database is on Supabase outside Egypt, and that means your data is transferred and stored outside Egypt. That is why we take your consent to the transfer, and we are bound by a cross-border data transfer permit from the Centre.

Article 7: Retention period

- A refused or cancelled request: 6 months.
- A completed booking: 3 years, for disputes and accounting.
- The intro video and references: for as long as the account is active plus one year, and 30 days if the request is refused.
- Complaints: two years. Place requests: one year.
- Reviews: for as long as the account exists, and you can remove them yourself.
- After the period we erase the data or make it anonymous.

Article 8: Your rights

- To know what data we hold and to see it.
- To correct, amend or delete.
- To withdraw your consent at any time.
- To object to processing or to restrict it to a certain scope.
- To know if your data is breached.
- We reply to your request within 6 working days, and a deletion request is made from inside the app or at omegasong9@gmail.com, and we carry it out within 30 days.

Article 9: Security

All connections are encrypted, and access to the verification record is limited. If a breach happens, we notify the Centre within 72 hours, and we notify you within 3 working days.

Article 10: Children

The app is for 18 and over. If we learn there is a child's data, we delete it.

Article 11: Advertising

We use Google AdMob, and Google may use the advertising identifier to show ads. You can turn off personalised ads from your phone's settings.

Article 12: Changes and complaints

If we change the policy, we publish a new version with a number and a date, and we ask for your agreement again if the change matters.

If you are not satisfied with our answer, you can complain to the Personal Data Protection Centre at pdpc.gov.eg.

Last updated: 7 December 2026. Version 1.0."""

// The documents follow the app's language, like every other screen.
fun termsText(): String = if (I18n.lang == "ar") TERMS_TEXT_AR else TERMS_TEXT_EN
fun privacyText(): String = if (I18n.lang == "ar") PRIVACY_TEXT_AR else PRIVACY_TEXT_EN

fun appVersion(ctx: Context): String =
  try { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "" } catch (e: Exception) { "" }

const val PRIVACY_VER = "privacy-1.0"
const val GATE_VER = "gate-1.0"
const val GUIDE_VER = "guide-1.0"

// The exact words the gate shows, copied from the legal document the owner delivered. The sha256 of this
// string is stored with every acceptance, so the record points at what the person actually read.
const val GATE_TEXT_AR = "«مرشد مصر» بيوصّلك بمرشدين سياحيين مرخّصين. عشان نقدر نوصّلك، بنجمع اسمك ورقم تليفونك وتفاصيل رحلتك، والمرشد بيشوفهم بعد ما يقبل طلبك. البيانات بتتخزن عند Supabase خارج مصر. مفيش صور بطاقة ولا صور رخصة بتتخزن عندنا."

fun openUrl(ctx: Context, url: String) {
  try { ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url))) } catch (e: Exception) { }
}

fun gateTextSha256(): String {
  val md = java.security.MessageDigest.getInstance("SHA-256")
  return md.digest(GATE_TEXT_AR.toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it) }
}

@Composable
fun ConsentGate(prefs: Prefs, onAccepted: () -> Unit) {
  val ctx = LocalContext.current
  val scope = rememberCoroutineScope()
  var agreeTerms by remember { mutableStateOf(false) }
  var agreePrivacy by remember { mutableStateOf(false) }
  var agreeTransfer by remember { mutableStateOf(false) }
  var refused by remember { mutableStateOf(false) }
  var doc by remember { mutableStateOf("") }

  if (doc.isNotBlank()) { DocScreen(doc, onClose = { doc = "" }); return }
  if (refused) { RefusedScreen(onBack = { refused = false }); return }

  val allThree = agreeTerms && agreePrivacy && agreeTransfer

  Column(Modifier.fillMaxSize().background(Sand).padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text("قبل ما تبدأ", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    // Sized to the words: a box that fills the screen under four lines reads like the text failed to load.
    Box(
      Modifier.fillMaxWidth().heightIn(max = 260.dp)
        .border(1.dp, Color(0xFFD9D2C0), RoundedCornerShape(10.dp))
        .verticalScroll(rememberScrollState()).padding(12.dp)
    ) {
      Text(GATE_TEXT_AR, fontSize = 15.sp, color = Color(0xFF2E2E2E))
    }
    // Three consents, each given on its own. None is ticked for anybody, and the cross-border transfer
    // is never folded into the other two.
    ConsentRow(agreeTerms, { agreeTerms = it }, "أوافق على شروط الاستخدام (نسخة 1.0).")
    ConsentRow(agreePrivacy, { agreePrivacy = it }, "أوافق على سياسة الخصوصية (نسخة 1.0).")
    ConsentRow(agreeTransfer, { agreeTransfer = it }, "موافق على نقل بياناتي وتخزينها خارج مصر (Supabase وGoogle).")
    Button(
      onClick = {
        val at = System.currentTimeMillis()
        prefs.consentVersion = GATE_VER
        prefs.consentAt = at
        // Everything the record has to carry, written on the phone first so a lost signal never loses it.
        prefs.consentRecord = org.json.JSONObject()
          .put("device_key", prefs.installId)
          .put("role", "tourist")
          .put("terms", TERMS_VERSION).put("privacy", PRIVACY_VER).put("gate", GATE_VER)
          .put("choice_terms", agreeTerms).put("choice_privacy", agreePrivacy).put("choice_transfer", agreeTransfer)
          .put("gate_sha256", gateTextSha256())
          .put("accepted_utc", at).put("app_version", appVersion(ctx))
          .put("device", android.os.Build.MODEL).toString()
        prefs.consentPending = true
        onAccepted()
        scope.launch {
          try {
            Api.recordConsentFull(prefs.installId, "tourist", TERMS_VERSION, PRIVACY_VER, GATE_VER, null,
              gateTextSha256(), appVersion(ctx), android.os.Build.MODEL, at)
            prefs.consentPending = false
          } catch (e: Exception) { }
        }
      },
      enabled = allThree,
      colors = ButtonDefaults.buttonColors(containerColor = Gold, disabledContainerColor = Color(0xFFD9D2C0)),
      modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
    ) { Text("موافق، يلا نبدأ", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White) }
    TextButton(onClick = { openUrl(ctx, PUBLIC_TERMS_URL) }, modifier = Modifier.fillMaxWidth()) {
      Text("الشروط وسياسة الخصوصية (نسخة عامة)", color = GoldDark, fontSize = 13.sp)
    }
    TextButton(onClick = { refused = true }, modifier = Modifier.fillMaxWidth()) {
      Text("مش موافق", color = Color(0xFF8B0000), fontSize = 15.sp)
    }
  }
}

@Composable
private fun ConsentRow(checked: Boolean, onChange: (Boolean) -> Unit, label: String) {
  Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
    Checkbox(checked = checked, onCheckedChange = onChange)
    Text(label, fontSize = 14.sp, modifier = Modifier.padding(end = 4.dp))
  }
}

@Composable
fun RefusedScreen(onBack: () -> Unit) {
  val ctx = LocalContext.current
  Column(
    Modifier.fillMaxSize().background(Sand).padding(24.dp),
    verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally
  ) {
    // The legal document's sentence, word for word. The gate runs before a language is chosen, so this
    // screen cannot follow the app language: it is Arabic, like the gate.
    Text("من غير موافقة مبنقدرش نشغّل التطبيق، ومش بنجمع أي بيانات. تقدر تقرا الشروط وسياسة الخصوصية في أي وقت.",
      fontSize = 17.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    Spacer(Modifier.height(20.dp))
    Button(onClick = onBack, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
      Text("اقرأ الشروط", color = Color.White)
    }
    Spacer(Modifier.height(8.dp))
    TextButton(onClick = { (ctx as? Activity)?.finish() }, modifier = Modifier.fillMaxWidth()) {
      Text("اقفل التطبيق", color = Color(0xFF8B0000))
    }
  }
}

@Composable
fun DocScreen(body: String, onClose: () -> Unit) {
  Column(Modifier.fillMaxSize().background(Sand).padding(18.dp)) {
    Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState())) {
      Text(body, fontSize = 14.sp, lineHeight = 22.sp)
      Spacer(Modifier.height(14.dp))
      Text(TERMS_SUPPORT_EMAIL, fontSize = 12.sp, color = Color(0xFF6A6A6A))
    }
    Spacer(Modifier.height(8.dp))
    Button(onClick = onClose, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
      Text(t("Back", "رجوع"), color = Color.White)
    }
  }
}
