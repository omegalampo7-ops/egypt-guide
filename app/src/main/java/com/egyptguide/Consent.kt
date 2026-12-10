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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.statusBarsPadding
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
const val TERMS_VERSION = "2026-12-09-legal-v1.1"
const val TERMS_SUPPORT_EMAIL = "omegasong9@gmail.com"
// The public copy of the terms, served without a sign-in, and the same link the store listing and the
// data-deletion entry use. The gate and the settings both open this one, never a private file.
const val PUBLIC_TERMS_URL = "https://omegalampo7-ops.github.io/egypt-guide/terms.html"
const val PUBLIC_PRIVACY_URL = "https://omegalampo7-ops.github.io/egypt-guide/privacy.html"

// Copied word for word from the legal document the owner delivered. It is here, in the app, and it is
// the same text the gate shows and the links open. A new version of the document means a new version
// string above, and everyone is asked again.
const val TERMS_TEXT_AR = """شروط الاستخدام

النسخة ١٫١ — سارية من ٩ ديسمبر ٢٠٢٦. استخدامك للتطبيق يعني موافقتك على هذه الشروط.

بند ١: من نحن

«مرشد مصر» تطبيق أندرويد يصل السائح بمرشدين سياحيين مصريين مرخّصين. يشغّل التطبيق «مرشد مصر»، ونشير إليه بـ«نحن».

للتواصل: omegasong9@gmail.com

نحن لسنا شركة سياحية، ولا منظّمي رحلات، ولا طرفًا في أي اتفاق بينك وبين المرشد.

بند ٢: ما يقدّمه التطبيق وما لا يقدّمه

- يعرض مرشدين مرخّصين، ويصل السائح بأحدهم.
- يرسل السائح طلب حجز: المدينة، والتاريخ، وعدد الأيام، وعدد الأفراد.
- يقبل المرشد الطلب أو يعتذر، ويظهر رقم هاتفه للسائح بعد القبول فقط.
- الدفع نقدًا بين السائح والمرشد. نحن لا نحصّل ولا نستلم أي مبلغ.
- لا نضمن جودة العمل ولا سلوك أي طرف، ولا نتحمّل مسؤولية اتفاق أو خلاف بينهما، في حدود ما يسمح به القانون المصري.
- الخريطة والأماكن مصدرها OpenStreetMap، وليست بيانات رسمية.

بند ٣: من يحق له الاستخدام

- يجب أن يكون عمرك ١٨ سنة أو أكثر.
- يجب أن يكون المرشد مصريًا، حاصلًا على ترخيص سارٍ من وزارة السياحة والآثار، ومقيّدًا في نقابة المرشدين السياحيين.
- إذا فقد المرشد ترخيصه أو أُوقف، وجب عليه إبلاغنا، ونحن نزيل حسابه من العرض.

بند ٤: تسجيل المرشد والتحقق

- يجب أن تكون البيانات التي تدخلها صحيحة ومملوكة لك: الاسم، والمدينة، واللغات، والسعر، والنبذة، ورقم الرخصة، وجهة إصدارها، وصورتك الشخصية.
- نراجع كل طلب تسجيل قبل ظهوره، ويحق لنا رفض أي حساب أو إيقافه.
- لا نطلب صور بطاقة الرقم القومي ولا صور الرخصة ولا نخزّنها. نتحقق من رقم الرخصة من السجل الرسمي، ونسجّل أننا تحققنا ومتى.
- أنت مسؤول عن بقاء رخصتك سارية طوال فترة ظهورك.
- يحق لنا طلب تحديث الرخصة أو مستندات إضافية في أي وقت.

بند ٥: الحجز

- الطلب ليس حجزًا مؤكدًا. يصبح الحجز مؤكدًا عندما يقبل المرشد.
- بعد القبول يرى السائح رقم المرشد، ويرى المرشد رقم السائح.
- أي تعديل في الموعد يتم بالاتفاق بينهما، ونحاول تسجيله في التطبيق.
- إذا اعتذر المرشد، يُغلق الطلب ولا يترتب على أي طرف التزام.

بند ٦: السعر والدفع

- يحدد المرشد سعره لليوم. السعر المعروض تقديري، والاتفاق النهائي بينه وبين السائح.
- الدفع نقدًا. لا نأخذ عمولة حاليًا، وإذا تغيّر ذلك نعلنه مسبقًا في التطبيق.
- يُحظر على المرشد أخذ عمولة من محلات أو تجّار، وهو محظور في قانون المرشدين السياحيين نفسه.

بند ٧: الإلغاء وحق الرجوع

- قبل قبول المرشد: يمكنك الإلغاء دون أي التزام.
- بعد القبول: أبلغ الطرف الآخر من التطبيق في أقرب وقت.
- يمنحك قانون حماية المستهلك حق الرجوع في التعاقد عن بُعد خلال ١٤ يومًا من التعاقد، إذا لم تُنفَّذ الخدمة. وإذا نُفّذت بالكامل، يسقط هذا الحق.
- أي مبلغ مدفوع يردّه المرشد مباشرة، لأننا لا نستلم أي مبلغ.

بند ٨: المحظورات

- انتحال شخصية أي شخص، أو استخدام رخصة لا تخصّك.
- التقييمات المزيفة، أو التقييم دون رحلة حقيقية.
- الإساءة أو التحرش أو التهديد أو التمييز.
- عرض خدماتك على السائح قبل قبول الطلب، أو محاولة الحصول على عمولة من خارج التطبيق.
- أي استخدام مخالف للقانون المصري.

بند ٩: المحتوى والتقييمات

- يجب أن يكون المحتوى الذي تكتبه حقيقيًا وغير مخالف للقانون.
- تمنحنا حق عرضه في التطبيق فقط، ويحق لنا إزالته إذا خالف الشروط.
- تُكتب المراجعة بعد رحلة مكتملة فقط.
- يحق لنا تصحيح أو إزالة أي محتوى يتضمن بيانات شخصية لشخص آخر.

بند ١٠: الشكاوى

تُقدَّم الشكوى من داخل التطبيق أو على omegasong9@gmail.com، مع ذكر اسمك ورقم الحجز وما حدث.

نرد خلال ٧ أيام عمل، ونتخذ إجراءً إذا ثبتت المخالفة: تنبيه، أو إيقاف، أو إزالة الحساب.

خارج التطبيق: جهاز حماية المستهلك على 19588 أو info@cpa.gov.eg، ومركز حماية البيانات الشخصية لمسائل الخصوصية.

بند ١١: حدود المسؤولية

- لا نتحمّل مسؤولية أفعال المرشد أو السائح، ولا أي خسارة أو إصابة أو ضرر يقع في الرحلة، في حدود القانون.
- لا يتضمن هذا البند أي إخلال بحقوقك المقررة في قانون حماية المستهلك، وأي بند يخالف ذلك باطل.
- نبذل ما نستطيعه في التحقق، لكن التحقق ليس ضمانًا.

بند ١٢: التعديلات

إذا عدّلنا الشروط، ننشر نسخة جديدة برقم وتاريخ، ونطلب موافقتك مرة أخرى قبل استخدام التطبيق. تبقى الموافقة السابقة محفوظة لدينا.

بند ١٣: القانون والمحاكم

يخضع تفسير هذه الشروط للقانون المصري، وتختص المحاكم المصرية بأي نزاع.

بند ١٤: حذف بياناتك

يمكنك طلب حذف بياناتك من داخل التطبيق: «حذف بياناتي» في الإعدادات، أو «امسح ملف المرشد» في منطقة المرشد، أو بإرسال الطلب إلى omegasong9@gmail.com. ننفّذ الطلب بعد مراجعته، ثم تُمحى البيانات المذكورة أعلاه، والحذف نهائي.

إذا كنت مرشدًا، يُحذف: ملفك بالكامل (الاسم، والمدينة، واللغات، والسعر، والنبذة، ورقم الرخصة وجهة إصدارها، وصورتك، وفيديو التعريف، والتوصيات)، والتقييمات والمراجعات المكتوبة عنك، ومنشوراتك في المجتمع، وسجل موافقتك على الشروط. تبقى حجوزات السائحين في حساباتهم، لكنها تُفصل عن اسمك ويُحذف منها التقييم والمراجعة، ويُلغى الطلب غير المقبول. وإذا كانت هناك رحلة مقبولة لم تنته، يجب إغلاقها أولًا.

إذا كنت سائحًا، يُحذف: الحجوزات التي أجريتها، والشكاوى التي أرسلتها، وطلبات الأماكن، وسجل موافقتك على الشروط.

ما يبقى بعد الحذف: سطر واحد في سجل طلبات الحذف يفيد بأن طلبًا نُفّذ وتاريخه، دون أي بيانات عنك. وإذا نصّت سياسة الخصوصية على احتفاظ ببعض البيانات لمدة معينة (البند ٧)، فإن طلب الحذف يلغي هذه المدة: نحذف حتى لو لم تنته المدة. أما الحجوزات والشكاوى وطلبات الأماكن المرسلة من جهاز آخر فتبقى على ذلك الجهاز حتى يطلب صاحبها حذفها.

آخر تحديث: ١٠ ديسمبر ٢٠٢٦. الإصدار ١٫٢.

الجهة المسؤولة: يشغّل التطبيق «مرشد مصر». للتواصل: omegasong9@gmail.com، وخدمة العملاء عبر البريد الإلكتروني فقط."""

const val PRIVACY_TEXT_AR = """سياسة الخصوصية

النسخة ١٫٢ — سارية من ١٠ ديسمبر ٢٠٢٦.

بند ١: الجهة المسؤولة عن بياناتك

الجهة المسؤولة عن بياناتك هي «مرشد مصر»، ونشير إليها بـ«نحن». للتواصل في أي طلب متعلق ببياناتك: omegasong9@gmail.com

بند ٢: البيانات التي نجمعها والغرض منها

- بيانات السائح: الاسم، ورقم الهاتف، وتفاصيل الحجز. الغرض: وصلك بالمرشد وإدارة الحجز.
- مفتاح الجهاز: رقم عشوائي على هاتفك بدلًا من حساب، لتتمكن من الوصول إلى حجوزاتك.
- بيانات المرشد: الاسم، والمدينة، واللغات، والسعر، والنبذة، والصورة، ورقم الرخصة، وجهة الإصدار، وحالة التحقق وتاريخه. الغرض: التحقق والعرض.
- فيديو تعريفي ومراجع، إذا رغب المرشد في إضافتها. الغرض: طمأنة السائح.
- لا تُخزَّن لدينا صور بطاقة الرقم القومي ولا صور الرخصة على الإطلاق.
- التقييمات والمحتوى الذي تكتبه، والشكاوى، وطلبات إضافة الأماكن.
- بيانات الإعلانات من Google AdMob، مثل معرّف الإعلان ومعلومات الجهاز.
- عدّاد تثبيت مُجمَّع، دون أي هوية.
- بلاطات الخريطة من OpenFreeMap: يرى الخادم عنوان الإنترنت الخاص بك، ولا نخزّنه.

الأساس القانوني: تنفيذ الخدمة التي طلبتها، وموافقتك الصريحة على جمع البيانات ونقلها خارج مصر.

بند ٣: من يطّلع على ماذا

- العلن: اسم المرشد، ومدينته، ولغاته، وسعره، وصورته، وتقييمه، وشارات التحقق، ورقم رخصته.
- المرشد: طلب الحجز الخاص بك وتفاصيل الرحلة، ورقمك بعد القبول.
- السائح: رقم المرشد بعد القبول.
- نحن: جميع البيانات، لأغراض المراجعة والشكاوى، وبأقل عدد ممكن من الأشخاص.
- لا يحصل أي طرف على بياناتك مقابل مال، ولا نبيعها.

بند ٤: متى يظهر رقم المرشد

يبقى رقم المرشد مخفيًا عن السائح حتى يقبل الطلب. وإذا اعتذر، لا يظهر الرقم. ويرى المرشد رقم السائح بعد القبول للاتفاق على التفاصيل.

بند ٥: الجهات التي نشارك معها

- Supabase: استضافة قاعدة البيانات، وخوادمها خارج مصر.
- Google AdMob: الإعلانات.
- OpenFreeMap: بلاطات الخريطة.
- Google ML Kit: تجري الترجمة على الجهاز، ولا يُرسَل النص. لكن التطبيق ينزّل نماذج الترجمة من خوادم Google في المرة الأولى، فيصل الطلب إلى Google.
- GitHub: نستعلم من api.github.com عن وجود إصدار أحدث، وننزّل التحديث من إصدارات المستودع، فيرى GitHub عنوان الإنترنت لجهازك وإصدار التطبيق.
- صفحات تُفتح في المتصفح ولا يُرسَل إليها شيء من التطبيق: صفحة الشروط، وقناة يوتيوب، والبحث في ويكيبيديا.
- نشارك كذلك إذا أوجب القانون ذلك أو صدر أمر قضائي.

بند ٦: نقل البيانات خارج مصر

قاعدة البيانات على Supabase خارج مصر، وهذا يعني نقل بياناتك وتخزينها خارج مصر. لذلك نأخذ موافقتك على النقل، ونلتزم بتصريح نقل البيانات عبر الحدود من المركز.

مكان تخزين البيانات

بياناتك محفوظة في قاعدة بيانات Supabase، والاستضافة في أيرلندا (منطقة الاتحاد الأوروبي، eu-west-1)، أي خارج مصر.
لطلب حذف بياناتك، الطريقان موجودان في التطبيق: السايح من الإعدادات ← «حذف بياناتي»، وده بيسجّل طلب في سجل طلبات الحذف وننفّذه بعد المراجعة. المرشد من منطقة المرشد ← «امسح ملف المرشد»، وده بيمسح ملفه من قاعدة البيانات فورًا بعد تأكيد الخادم، مش طلب مستني؛ ولو مش قادر تدخل على ملفك، الإعدادات ← «حذف بياناتي» بتسجّل طلب حذف نراجعه. ويمكن كذلك المراسلة على omegasong9@gmail.com بعنوان «طلب حذف بيانات». ويبقى سطر واحد في سجل طلبات الحذف يفيد بأن الطلب نُفّذ وتاريخه، دون أي بيانات عنك.

بند ٧: مدة الاحتفاظ

- طلب مرفوض أو ملغى: ٦ أشهر.
- حجز مكتمل: ٣ سنوات، لأغراض النزاعات والمحاسبة.
- فيديو التعريف والمراجع: طوال عمل الحساب ثم سنة إضافية، و٣٠ يومًا إذا رُفض الطلب.
- الشكاوى: سنتان. وطلبات إضافة الأماكن: سنة.
- المراجعات: طوال وجود الحساب، ويمكنك إزالتها بنفسك.
- بعد انتهاء المدة نمحو البيانات أو نجعلها مجهولة الهوية.

بند ٨: حقوقك

- معرفة البيانات التي نحتفظ بها والاطلاع عليها.
- تصحيحها أو تعديلها أو حذفها.
- سحب موافقتك في أي وقت.
- الاعتراض على المعالجة أو تقييدها في نطاق معين.
- العلم بأي اختراق لبياناتك.
- نرد على طلبك خلال ٦ أيام عمل، ويُقدَّم طلب الحذف من داخل التطبيق أو على omegasong9@gmail.com، وننفّذه بعد مراجعته.

بند ٩: الأمان

جميع الاتصالات مشفّرة، والوصول إلى سجل التحقق محدود. وفي حال أي اختراق، نبلّغ المركز خلال ٧٢ ساعة، ونبلّغك خلال ٣ أيام عمل.

بند ١٠: الأطفال

التطبيق لمن هم في الثامنة عشرة أو أكثر. وإذا علمنا بوجود بيانات لطفل، نحذفها.

بند ١١: الإعلانات

نستخدم Google AdMob، وقد تستخدم Google معرّف الإعلان لعرض الإعلانات. ويمكنك إيقاف الإعلانات المخصّصة من إعدادات هاتفك.

بند ١٢: التغييرات والشكاوى

إذا عدّلنا السياسة، ننشر نسخة جديدة برقم وتاريخ، ونطلب موافقتك مرة أخرى إذا كان التغيير مهمًا.

إذا لم تكن راضيًا عن ردّنا، يمكنك تقديم شكوى إلى مركز حماية البيانات الشخصية على pdpc.gov.eg.

آخر تحديث: ٩ ديسمبر ٢٠٢٦. الإصدار ١٫١."""

const val TERMS_TEXT_EN = """Terms of Use

Version 1.1 - in force from 9 December 2026. Using the app means you agree to these terms.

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

Last updated: 10 December 2026. Version 1.2.

Responsible party: the app is operated by "Egypt Guide". Contact: omegasong9@gmail.com, and customer service is email only."""

const val PRIVACY_TEXT_EN = """Privacy Policy

Version 1.2 - in force from 10 December 2026.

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

Where your data is stored

Your data is kept in a Supabase database hosted in Ireland (European Union region, eu-west-1), which is outside Egypt.
To ask for your data to be deleted, both routes exist in the app. A tourist: Settings > "Delete my data", which records a request in the deletion request log and we carry it out after review. A guide: in the guide area > "Delete my guide profile", which removes the profile from the database immediately once the server confirms it, not a request waiting for review; and if you cannot get into your profile, Settings > "Delete my data" records a request we review. You can also write to omegasong9@gmail.com with the subject "data deletion request". One line stays in the deletion request log saying that a request was carried out and when, with no data about you.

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
- We reply to your request within 6 working days, and a deletion request is made from inside the app or at omegasong9@gmail.com, and we carry it out after reviewing it.

Article 9: Security

All connections are encrypted, and access to the verification record is limited. If a breach happens, we notify the Centre within 72 hours, and we notify you within 3 working days.

Article 10: Children

The app is for 18 and over. If we learn there is a child's data, we delete it.

Article 11: Advertising

We use Google AdMob, and Google may use the advertising identifier to show ads. You can turn off personalised ads from your phone's settings.

Article 12: Changes and complaints

If we change the policy, we publish a new version with a number and a date, and we ask for your agreement again if the change matters.

If you are not satisfied with our answer, you can complain to the Personal Data Protection Centre at pdpc.gov.eg.

Last updated: 9 December 2026. Version 1.1."""

// The documents follow the app's language, like every other screen.
fun termsText(): String = if (I18n.lang == "ar") TERMS_TEXT_AR else TERMS_TEXT_EN
fun privacyText(): String = if (I18n.lang == "ar") PRIVACY_TEXT_AR else PRIVACY_TEXT_EN

fun appVersion(ctx: Context): String =
  try { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "" } catch (e: Exception) { "" }

const val PRIVACY_VER = "privacy-1.2"
const val GATE_VER = "gate-1.2"
const val GUIDE_VER = "guide-1.0"

// The exact words the gate shows, copied from the legal document the owner delivered. The sha256 of this
// string is stored with every acceptance, so the record points at what the person actually read.
const val GATE_TEXT_AR = "«مرشد مصر» يوصلك بمرشدين سياحيين مرخّصين. ولكي نتمكن من ذلك نجمع اسمك ورقم هاتفك وتفاصيل رحلتك، ويراها المرشد بعد قبول طلبك. وتُخزَّن البيانات خارج مصر، على خدمة استضافة Supabase. ولا نخزّن صور بطاقة الرقم القومي ولا صور الرخصة."

fun openUrl(ctx: Context, url: String) {
  try { ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url))) } catch (e: Exception) { }
}

/** A Latin word inside an Arabic sentence gets reordered at a line break by the bidi algorithm, and
 *  that can flip the meaning on screen. Each Latin run is wrapped in a first-strong isolate
 *  (U+2068 ... U+2069) so it stays one left-to-right unit. A trailing full stop stays outside the
 *  isolate, otherwise it is drawn on the wrong side of the word. */
fun bidiSafe(s: String): String =
  Regex("[A-Za-z][A-Za-z0-9@:/_+]*(?:\\.[A-Za-z0-9@:/_+]+)*").replace(s) { m -> "\u2068" + m.value + "\u2069" }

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

  Column(Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text("قبل ما تبدأ", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    // Sized to the words: a box that fills the screen under four lines reads like the text failed to load.
    Box(
      Modifier.fillMaxWidth().heightIn(max = 260.dp)
        .border(1.dp, Color(0xFFD9D2C0), RoundedCornerShape(10.dp))
        .verticalScroll(rememberScrollState()).padding(12.dp)
    ) {
      Text(bidiSafe(GATE_TEXT_AR), fontSize = 15.sp, color = Color(0xFF2E2E2E))
    }
    // Three consents, each given on its own. None is ticked for anybody, and the cross-border transfer
    // is never folded into the other two.
    ConsentRow(agreeTerms, { agreeTerms = it }, "أوافق على شروط الاستخدام (نسخة ١٫١).")
    ConsentRow(agreePrivacy, { agreePrivacy = it }, "أوافق على سياسة الخصوصية (نسخة ١٫١).")
    ConsentRow(agreeTransfer, { agreeTransfer = it }, "أوافق على نقل بياناتي وتخزينها خارج مصر، والاستضافة على خدمة Supabase، والإعلانات عبر خدمة Google AdMob.")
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
    ) { Text("أوافق وأبدأ", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White) }
    TextButton(onClick = { openUrl(ctx, PUBLIC_TERMS_URL) }, modifier = Modifier.fillMaxWidth()) {
      Text("الشروط وسياسة الخصوصية (نسخة عامة)", color = GoldDark, fontSize = 13.sp)
    }
    TextButton(onClick = { refused = true }, modifier = Modifier.fillMaxWidth()) {
      Text("غير موافق", color = Color(0xFF8B0000), fontSize = 15.sp)
    }
  }
}

@Composable
private fun ConsentRow(checked: Boolean, onChange: (Boolean) -> Unit, label: String) {
  Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
    Checkbox(checked = checked, onCheckedChange = onChange)
    Text(bidiSafe(label), fontSize = 14.sp, modifier = Modifier.padding(end = 4.dp))
  }
}

@Composable
fun RefusedScreen(onBack: () -> Unit) {
  val ctx = LocalContext.current
  Column(
    Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(24.dp),
    verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally
  ) {
    // The legal document's sentence, word for word. The gate runs before a language is chosen, so this
    // screen cannot follow the app language: it is Arabic, like the gate.
    Text("بدون موافقة لا يمكن تشغيل التطبيق، ولا نجمع أي بيانات. ويمكنك قراءة الشروط وسياسة الخصوصية في أي وقت.",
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
  Column(Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(18.dp)) {
    Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState())) {
      Text(bidiSafe(body), fontSize = 14.sp, lineHeight = 22.sp)
      Spacer(Modifier.height(14.dp))
      Text(TERMS_SUPPORT_EMAIL, fontSize = 12.sp, color = Color(0xFF6A6A6A))
    }
    Spacer(Modifier.height(8.dp))
    Button(onClick = onClose, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
      Text(t("Back", "رجوع"), color = Color.White)
    }
  }
}
