/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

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
import androidx.compose.foundation.selection.toggleable
import androidx.compose.ui.semantics.Role
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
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
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

/**
 * The terms and the privacy notice. The legal study's final wording replaces these two strings and
 * the version below moves with it: a new version means everyone is asked again.
 */
const val TERMS_VERSION = "2026-12-11-legal-v1.3"
const val TERMS_SUPPORT_EMAIL = "omegasong9@gmail.com"
// The public copy of the terms, served without a sign-in, and the same link the store listing and the
// data-deletion entry use. The gate and the settings both open this one, never a private file.
const val PUBLIC_TERMS_URL = "https://omegalampo7-ops.github.io/egypt-guide/terms.html"
const val PUBLIC_PRIVACY_URL = "https://omegalampo7-ops.github.io/egypt-guide/privacy.html"

// Copied word for word from the legal document the owner delivered. It is here, in the app, and it is
// the same text the gate shows and the links open. A new version of the document means a new version
// string above, and everyone is asked again.
const val TERMS_TEXT_AR = """شروط الاستخدام

النسخة ١٫٣ — بند ١٤: الملكية الفكرية والحقوق

التطبيق «مرشد مصر» وكوده وتصميمه ونصوصه واسمه ملك أوميجا سونج، وكل الحقوق محفوظة. ممنوع نسخ التطبيق أو تعديله أو إعادة نشره أو توزيعه أو استخدامه داخل تطبيق أو خدمة أخرى، وممنوع استخدام اسم «مرشد مصر» أو شعاره في أي شيء يخصك بدون إذن كتابي. تفاصيل الحقوق في صفحة الحقوق: https://omegalampo7-ops.github.io/egypt-guide/rights.html

آخر تحديث: ١١ ديسمبر ٢٠٢٦.

بند ١: عن التطبيق

«مرشد مصر» تطبيق أندرويد يتيح للسائحين الاطلاع على ملفات المرشدين وإرسال طلبات الرحلات، ويتيح للمرشدين مراجعة الطلبات والرد عليها. للتواصل: omegasong9@gmail.com.

بند ٢: ما يقدمه التطبيق

يعرض التطبيق ملفات المرشدين ويسهّل إرسال طلبات الرحلات. الطلب المرسل إلى مرشد محدد يصل إليه، والطلب المفتوح يمكن للمرشدين المعتمدين الاطلاع على تفاصيله المتاحة في التطبيق. يصبح الطلب مؤكداً داخل التطبيق عندما يقبله المرشد. بعد القبول يظهر رقم كل طرف للطرف الآخر.

يتفق السائح والمرشد مباشرة على تفاصيل الرحلة والسعر النهائي. الدفع نقداً بينهما، والتطبيق لا يستلم أي مبلغ ولا يضيف عمولة إلى السعر. التطبيق لا يدير تنفيذ الرحلة.

الخريطة والأماكن مبنية على بيانات OpenStreetMap، وهي ليست بيانات رسمية.

بند ٣: من يمكنه استخدام التطبيق

التطبيق مخصص للبالغين بعمر ١٨ سنة أو أكثر.

يشترط التطبيق أن يكون المرشد مصرياً وحاصلاً على ترخيص سياحي سارٍ. لا نعرض ملفاً إذا انتهى الترخيص أو أوقف. يمكن للمرشد مراسلتنا لتحديث بيانات ملفه.

بند ٤: ملف المرشد ومراجعته

أدخل بيانات تخصك وتصف ملفك، مثل الاسم والمدينة واللغات والسعر والنبذة ورقم الترخيص وجهة إصداره وصورتك الشخصية. نراجع طلب التسجيل قبل عرض الملف، وقد نرفضه أو نوقف عرضه إذا لم تتطابق المعلومات أو تعذر التحقق منها. قد نطلب تحديث بيانات الترخيص أو معلومات إضافية لمراجعة الملف.

لا يطلب التطبيق صور بطاقة الرقم القومي أو صور الترخيص ولا يخزنها. نسجل نتيجة التحقق من رقم الترخيص وتاريخ المراجعة.

بند ٥: الطلبات والحجوزات

إرسال طلب الرحلة لا يعني أن المرشد قبله. يظهر في التطبيق أن الطلب أصبح مقبولاً عندما يرد المرشد بالقبول. بعد القبول، يتواصل الطرفان مباشرة لترتيب التفاصيل. إذا اعتذر المرشد أو ألغى السائح الطلب، يظهر ذلك في حالة الطلب داخل التطبيق.

بند ٦: السعر والدفع

يحدد المرشد السعر اليومي الذي يعرضه في ملفه. يتفق السائح والمرشد على السعر النهائي مباشرة قبل الرحلة. الدفع نقداً بينهما. لا يتلقى التطبيق دفعة ولا عمولة.

لا يسمح التطبيق بإضافة عمولات من المتاجر أو التجار إلى خدمة المرشد.

بند ٧: الإلغاء

قبل قبول المرشد، يمكنك إلغاء الطلب من التطبيق. بعد القبول، أبلغ الطرف الآخر من التطبيق أو عبر وسيلة التواصل التي ظهرت بعد القبول. أي مبلغ دفعه السائح مباشرة إلى المرشد يعيده المرشد إليه مباشرة، لأن التطبيق لا يستلم أي مبالغ.

بند ٨: قواعد الاستخدام والمحتوى

- لا تنتحل شخصية شخص آخر ولا تستخدم ترخيصاً لا يخصك.
- لا تكتب تقييماً مزيفاً أو تقييماً عن رحلة لم تحدث.
- اكتب محتوى يصف تجربة حقيقية، ولا تنشر إساءة أو تهديداً أو بيانات شخصية لشخص آخر.
- لا تنشر محتوى يخالف قواعد التطبيق؛ يمكن إخفاء المحتوى أو إزالته من التطبيق.
- لا تعرض عمولة متجر أو تاجر ضمن خدمة المرشد في التطبيق.

بند ٩: المحتوى الذي ترسله

تظل مسؤولاً عن النصوص والصور التي تختار إرسالها. تمنح التطبيق إذناً بعرضها داخل وظائف التطبيق التي أرسلتها إليها، مثل ملف المرشد أو منشور المجتمع. قد نزيل محتوى من التطبيق إذا خالف قواعد الاستخدام أعلاه.

بند ١٠: الشكاوى والتواصل

يمكنك إرسال شكوى من داخل التطبيق أو إلى omegasong9@gmail.com. أرسل اسمك ورقم الطلب وما حدث حتى نتمكن من مراجعته. نرد خلال ٧ أيام عمل، ونتخذ إجراءً داخل التطبيق إذا ثبتت مخالفة قواعده، مثل التنبيه أو إيقاف الملف أو إزالة المحتوى.

بند ١١: دور التطبيق

يعرض التطبيق ملفات المرشدين ويسهّل إرسال طلبات التواصل. يتفق السائح والمرشد مباشرة على تفاصيل الرحلة، ويجري تنفيذها بينهما خارج إدارة التطبيق. نراجع ملفات المرشدين قبل عرضها، لكن ظهور الملف لا يعني أن التطبيق يدير الرحلة.

بند ١٢: التعديلات

إذا غيّرنا الشروط، ننشر نسخة جديدة برقم وتاريخ، وتعرض بوابة التطبيق رقم النسخة التي توافق عليها قبل استخدام التطبيق.

بند ١٣: حذف البيانات

يمكنك طلب حذف بياناتك من وظيفة الحذف في التطبيق أو بإرسال طلب إلى omegasong9@gmail.com. نراجع الطلب ونتابع معك.

إذا كنت مرشداً، لا يُحذف ملفك إذا كانت لديك رحلة مقبولة لم تنتهِ، إلى أن تنهيها أو تلغيها. عند حذف ملفك، يُحذف ملفك ومنشوراتك وردودك، وتُحذف معها ردود المستخدمين الآخرين على منشوراتك، لأن الردود مرتبطة بالمنشور نفسه. تتحول طلباتك التي حالتها «مطلوب» إلى «ملغى». تظل حجوزاتك ظاهرة في حسابات السائحين، لكن يُزال منها معرّف المرشد والتقييم والمراجعة. ويبقى سجل موافقتك على الشروط محفوظاً.

إذا كنت سائحاً، تُحذف حجوزاتك وشكاواك وطلبات إضافة الأماكن ومنشوراتك وردودك وسجلات موافقتك وسجل تثبيت التطبيق. يبقى صف طلب الحذف من دون معرّف لك.

آخر تحديث: ١١ ديسمبر ٢٠٢٦. الإصدار ١٫٣.

الجهة المسؤولة عن تشغيل التطبيق: «مرشد مصر». للتواصل: omegasong9@gmail.com."""

const val PRIVACY_TEXT_AR = """سياسة الخصوصية

النسخة ١٫٢ — آخر تحديث: ١٠ ديسمبر ٢٠٢٦.

بند ١: عن التطبيق والتواصل

«مرشد مصر» تطبيق يتيح للسائحين الاطلاع على ملفات المرشدين وإرسال طلبات الرحلات. للتواصل بشأن بياناتك أو استخدام التطبيق: omegasong9@gmail.com.

بند ٢: البيانات التي يستخدمها التطبيق

يعالج التطبيق البيانات التي تدخلها عند استخدامه، ومنها:

- بيانات السائح: الاسم، ورقم الهاتف أو وسيلة التواصل، وتفاصيل طلب الرحلة مثل المدينة والتاريخ وعدد الأيام وعدد الأشخاص والملاحظات.
- بيانات المرشد: الاسم، والمدينة، والنبذة، واللغات، والسعر، ورقم الترخيص وجهة إصداره، والصورة التي تختار إضافتها، وحالة مراجعة الملف. يمكن إضافة فيديو تعريفي أو توصيات اختيارية.
- محتوى المجتمع: الاسم الظاهر والنص والصورة الاختيارية والمدينة، والردود والتقييمات والبلاغات وطلبات إضافة الأماكن التي ترسلها.
- مفتاح عشوائي ينشئه التطبيق على الجهاز لاستخدام بعض وظائف التطبيق دون إنشاء حساب بكلمة مرور.
- سجل الموافقة: نسخ الشروط والخصوصية وبوابة الموافقة التي اختيرت، ووقت الموافقة، وإصدار التطبيق وبعض معلومات الجهاز اللازمة لتسجيلها.
- معلومات إعلانية، مثل معرّف الإعلانات ومعلومات الجهاز، عند عرض إعلانات Google AdMob.
- عدّاد تثبيت مجمّع لقياس عدد مرات تثبيت التطبيق.

لا يخزّن التطبيق صور بطاقة الرقم القومي أو صور الترخيص. وقد تختار رفع صورة ملف شخصي أو فيديو أو صورة لمنشور.

بند ٣: استخدام البيانات وإظهارها

تُستخدم البيانات لتشغيل وظائف التطبيق، مثل عرض ملفات المرشدين، ومراجعة الملفات قبل عرضها، وإرسال طلبات الرحلات، وتشغيل المجتمع والبلاغات، وحفظ التفضيلات وسجل الموافقة، وعرض الإعلانات.

تظهر بيانات ملف المرشد التي يعرضها التطبيق للآخرين، ومنها الاسم والمدينة واللغات والسعر والصورة والتقييمات وشارات التحقق ورقم الترخيص. يمكن أن تظهر منشورات المجتمع وردوده وأسماؤها الظاهرة والصور التي أضافها أصحابها.

إذا أرسلت طلبًا إلى مرشد معيّن، يطّلع ذلك المرشد على بيانات الطلب ووسيلة تواصلك. في الطلب المفتوح، يرى المرشدون المعتمدون تفاصيل الرحلة المتاحة لهم، ولا تظهر وسيلة تواصلك لهم قبل قبول أحدهم. بعد قبول الطلب، يظهر رقم كل طرف للطرف الآخر.

مشغّلو التطبيق الذين يديرون الخدمة يمكنهم الاطلاع على البيانات المخزنة لأغراض مراجعة الملفات وتشغيل الوظائف ومتابعة البلاغات.

بند ٤: أماكن التخزين والخدمات الأخرى

قاعدة البيانات والصور والملفات التي يرفعها المستخدمون مستضافة لدى Supabase على خوادم خارج مصر. عند إرسال البيانات إلى التطبيق، تنتقل إلى تلك الخوادم. تعرض بوابة الموافقة هذا الأمر وتطلب موافقتك على نقل البيانات وتخزينها خارج مصر قبل المتابعة.

للاطلاع على معلومات مركز حماية البيانات الشخصية بشأن نقل البيانات خارج مصر: https://pdpc.gov.eg/laws

يتصل التطبيق بخدمات أخرى لتشغيل وظائفه:

- Google AdMob لعرض الإعلانات وقياسها. قد تتلقى Google معرّف الإعلانات ومعلومات الجهاز وعنوان الإنترنت.
- OpenFreeMap لتحميل بلاطات الخريطة. يرى خادم الخرائط عنوان الإنترنت عند طلب البلاطات.
- Google ML Kit لتنزيل نماذج الترجمة عند الحاجة؛ تتم الترجمة على الجهاز ولا يُرسل نص الترجمة إلى Google وفق طريقة تشغيل هذه الوظيفة.
- GitHub للتحقق من وجود إصدار أحدث وتنزيل ملفات التحديث؛ يرى GitHub عنوان الإنترنت وإصدار التطبيق.
- عند فتح صفحة الشروط أو قناة يوتيوب أو بحث ويكيبيديا في المتصفح، يرسل المتصفح طلبًا إلى الموقع الذي فتحته.

بند ٥: حذف البيانات

يمكنك حذف المنشورات التي أنشأتها من داخل التطبيق. لطلب حذف بياناتك الأخرى، استخدم وظيفة الحذف في التطبيق أو راسلنا على omegasong9@gmail.com. اذكر اسم الملف أو وسيلة التواصل التي استخدمتها حتى نعرف البيانات المقصودة. نراجع الطلب ونتابع معك. قد تحتاج بعض الرحلات المقبولة إلى إغلاقها قبل حذف ملف المرشد.

بند ٦: الإعلانات والعمر

التطبيق مخصص للبالغين بعمر ١٨ سنة أو أكثر. يعرض التطبيق إعلانات من Google AdMob. يمكنك تغيير إعدادات الإعلانات المخصصة من إعدادات جهازك.

بند ٧: تغييرات هذه الصفحة

إذا غيّرنا هذه الصفحة، نحدّث رقم النسخة وتاريخها. تعرض بوابة التطبيق رقم نسخة سياسة الخصوصية التي توافق عليها.

للتواصل: omegasong9@gmail.com"""

const val TERMS_TEXT_EN = """Terms of Use

Version 1.3. Clause 14: Intellectual property and rights

The Egypt Guide app, its code, its design, its written content and its name belong to OMEGA Song, and all rights are reserved. Copying, modifying, redistributing or using the app, or using the Egypt Guide name or logo, without written permission is prohibited. Full terms: https://omegalampo7-ops.github.io/egypt-guide/rights.html

Last updated: 11 December 2026.

Clause 1: About the app

Egypt Guide is an Android app that lets tourists view guide profiles and send trip requests, and lets guides review and respond to requests. Contact: omegasong9@gmail.com.

Clause 2: What the app does

The app displays guide profiles and makes it easier to send trip requests. A request sent to a specific guide reaches that guide, and an open request can be viewed by approved guides with the details available in the app. A request is marked as accepted in the app when the guide accepts it. After acceptance, each person's phone number is shown to the other.

The tourist and guide agree directly on the trip details and final price. They pay each other in cash, and the app does not receive any payment or add a commission to the price. The app does not manage the trip.

The map and places are based on OpenStreetMap data and are not official data.

Clause 3: Who can use the app

The app is intended for adults aged 18 or older.

The app requires a guide to be Egyptian and to have a valid tourism licence. We do not display a profile if the licence has expired or been suspended. A guide can contact us to update their profile information.

Clause 4: Guide profiles and review

Enter information about yourself that describes your profile, such as your name, city, languages, price, bio, licence number and issuing authority, and your photo. We review registration requests before displaying a profile, and may reject one or stop displaying it if the information does not match or cannot be verified. We may ask for updated licence information or additional information to review the profile.

The app does not ask for or store national ID card images or licence images. We record the result of the licence number check and the date of review.

Clause 5: Requests and bookings

Sending a trip request does not mean the guide has accepted it. The app shows the request as accepted when the guide responds with acceptance. After acceptance, the two parties contact each other directly to arrange the details. If the guide declines or the tourist cancels the request, the app shows that in the request status.

Clause 6: Price and payment

The guide sets the daily price shown in their profile. The tourist and guide agree directly on the final price before the trip. They pay each other in cash. The app does not receive payment or a commission.

The app does not allow shops or traders to add commissions to the guide's service.

Clause 7: Cancellation

You can cancel a request in the app before the guide accepts it. After acceptance, notify the other person in the app or through the contact method shown after acceptance. If the tourist paid the guide directly, the guide returns that payment directly to the tourist, because the app does not receive payments.

Clause 8: Use and content rules

- Do not impersonate someone else or use a licence that does not belong to you.
- Do not write a fake rating or rate a trip that did not happen.
- Write content describing a real experience, and do not post abuse, threats, or another person's personal information.
- Do not post content that breaks the app's rules. Content may be hidden or removed from the app.
- Do not include a shop's or trader's commission in the guide's service in the app.

Clause 9: Content you submit

You remain responsible for the text and photos you choose to submit. You give the app permission to display them within the app features you submitted them to, such as a guide profile or community post. We may remove content from the app if it breaks the use rules above.

Clause 10: Complaints and contact

You can submit a complaint in the app or email omegasong9@gmail.com. Include your name, request number, and what happened so we can review it. We reply within 7 business days and take action inside the app if a violation of its rules is confirmed, such as issuing a warning, stopping a profile from being shown, or removing content.

Clause 11: The app's role

The app displays guide profiles and makes it easier to send contact requests. The tourist and guide agree directly on trip details, and the trip is carried out between them outside the app's management. We review guide profiles before displaying them, but a displayed profile does not mean the app manages the trip.

Clause 12: Changes

If we change the terms, we publish a new version number and date. The app's consent gate shows the version you are agreeing to before you use the app.

Clause 13: Deleting data

You can request deletion of your data using the deletion feature in the app or by emailing omegasong9@gmail.com. We review the request and follow up with you.

If you are a guide, your profile is not deleted while you have an accepted trip that has not ended, until you finish or cancel it. When your profile is deleted, your profile and posts are deleted, along with your replies and other users' replies to your posts, because the replies are linked to the post itself. Your requests with the status "requested" are changed to "cancelled". Your bookings remain visible in tourists' accounts, but the guide ID, rating, and review are removed from them. Your terms consent record is retained.

If you are a tourist, your bookings, complaints, place-addition requests, posts, replies, consent records, and install record are deleted. The deletion-request row remains without an identifier for you.

Last updated: 11 December 2026. Version 1.3.

The app operator: Egypt Guide. Contact: omegasong9@gmail.com."""

const val PRIVACY_TEXT_EN = """Privacy Policy

Version 1.2. Last updated: 10 December 2026.

Clause 1: About the app and contact

Egypt Guide is an app that lets tourists view guide profiles and send trip requests. To contact us about your data or use of the app: omegasong9@gmail.com.

Clause 2: Data the app uses

The app processes information you enter when using it, including:

- Tourist information: name, phone number or other contact method, and trip request details such as city, date, number of days, number of people, and notes.
- Guide information: name, city, bio, languages, price, licence number and issuing authority, any photo you choose to add, and profile review status. A guide may choose to add an introduction video or references.
- Community content: display name, text, optional photo and city, replies, ratings, reports, and place-addition requests you submit.
- A random key created by the app on your device to use some app features without creating an account with a password.
- Consent record: the versions of the terms, privacy policy and consent gate selected, the time of consent, the app version, and some device information needed to record it.
- Advertising information, such as the advertising ID and device information, when Google AdMob ads are shown.
- An aggregated install counter used to measure the number of app installs.

The app does not store national ID card images or licence images. You may choose to upload a profile photo, video, or post photo.

Clause 3: How data is used and shown

Data is used to operate app features, such as displaying guide profiles, reviewing profiles before they are shown, sending trip requests, operating the community and reports, saving preferences and consent records, and showing ads.

Information from a guide profile that the app displays to others may include the guide's name, city, languages, price, photo, ratings, verification badges, and licence number. Community posts, replies, their display names, and photos added by their authors may also be shown.

If you send a request to a specific guide, that guide can see the request details and your contact method. For an open request, approved guides can see the trip details available to them, but your contact method is not shown to them until one of them accepts. After the request is accepted, each person's phone number is shown to the other.

People operating the app who manage the service can access stored data to review profiles, operate features, and handle reports.

Clause 4: Storage locations and other services

The database, photos, and files uploaded by users are hosted by Supabase on servers outside Egypt. When you submit data to the app, it is transferred to those servers. The consent gate shows this and asks you to agree to the transfer and storage of data outside Egypt before continuing.

For information from the Personal Data Protection Center about transfers of data outside Egypt: https://pdpc.gov.eg/laws

The app connects to other services to operate its features:

- Google AdMob displays and measures ads. Google may receive the advertising ID, device information, and internet address.
- OpenFreeMap loads map tiles. The map server can see your internet address when map tiles are requested.
- Google ML Kit downloads translation models when needed. Translation is performed on the device, and translation text is not sent to Google under the way this feature operates.
- GitHub is used to check for a newer version and download update files. GitHub can see the internet address and app version.
- When you open the terms page, the YouTube channel, or a Wikipedia search in your browser, the browser sends a request to the site you opened.

Clause 5: Deleting data

You can delete posts you created from inside the app. To request deletion of your other data, use the deletion feature in the app or email us at omegasong9@gmail.com. Include the profile name or contact method you used so we can identify the data involved. We review the request and follow up with you. Some accepted trips may need to be closed before a guide profile can be deleted.

Clause 6: Ads and age

The app is intended for adults aged 18 or older. The app shows ads from Google AdMob. You can change personalized ad settings in your device settings.

Clause 7: Changes to this page

If we change this page, we update its version number and date. The app's consent gate shows the version of the privacy policy you are agreeing to.

Contact: omegasong9@gmail.com"""

// The documents follow the app's language, like every other screen.
fun termsText(arabic: Boolean = I18n.lang == "ar"): String = if (arabic) TERMS_TEXT_AR else TERMS_TEXT_EN
fun privacyText(arabic: Boolean = I18n.lang == "ar"): String = if (arabic) PRIVACY_TEXT_AR else PRIVACY_TEXT_EN

fun appVersion(ctx: Context): String =
  try { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "" } catch (e: Exception) { "" }

const val PRIVACY_VER = "privacy-1.2"
const val GATE_VER = "gate-1.3"
const val GUIDE_VER = "guide-1.0"

// The exact words the gate shows, copied from the legal document the owner delivered. The sha256 of this
// string is stored with every acceptance, so the record points at what the person actually read.
const val GATE_TEXT_AR = "«مرشد مصر» يوصلك بمرشدين سياحيين. ولكي نتمكن من ذلك نجمع اسمك ورقم هاتفك وتفاصيل رحلتك، ويراها المرشد بعد قبول طلبك. وتُخزَّن البيانات خارج مصر، على خدمة استضافة Supabase. ولا نخزّن صور بطاقة الرقم القومي ولا صور الرخصة."

// The same four sentences in English, for a device whose language is English. Written here, not
// machine-translated, because a consent screen is the one place a wrong word is a legal problem.
const val GATE_TEXT_EN = "Egypt Guide connects you with tourist guides. To do that we collect your name, your phone number and your trip details, and the guide sees them after accepting your request. The data is stored outside Egypt, on Supabase hosting. We do not store national ID card images or licence images."

// The gate follows the device language until the person picks one, then follows the pick. The rest of
// the app keeps its own default: this decides the gate only.
fun gateArabic(prefs: Prefs): Boolean {
  val lang = if (prefs.langPicked) prefs.lang else java.util.Locale.getDefault().language
  return lang == "ar"
}

fun gateText(arabic: Boolean): String = if (arabic) GATE_TEXT_AR else GATE_TEXT_EN

fun openUrl(ctx: Context, url: String) {
  try { ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url))) } catch (e: Exception) { }
}

/** A Latin word inside an Arabic sentence gets reordered at a line break by the bidi algorithm, and
 *  that can flip the meaning on screen. Each Latin run is wrapped in a first-strong isolate
 *  (U+2068 ... U+2069) so it stays one left-to-right unit. A trailing full stop stays outside the
 *  isolate, otherwise it is drawn on the wrong side of the word. */
fun bidiSafe(s: String): String =
  // A run of Latin words separated by single spaces is ONE isolate: isolating each word separately let
  // the Arabic line reorder "Google AdMob" into "AdMob Google".
  Regex("[A-Za-z][A-Za-z0-9@:/_+]*(?:\\.[A-Za-z0-9@:/_+]+)*(?: [A-Za-z][A-Za-z0-9@:/_+]*(?:\\.[A-Za-z0-9@:/_+]+)*)*").replace(s) { m -> "\u2068" + m.value + "\u2069" }

fun gateTextSha256(arabic: Boolean = true): String {
  val md = java.security.MessageDigest.getInstance("SHA-256")
  return md.digest(gateText(arabic).toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it) }
}

@Composable
fun ConsentGate(prefs: Prefs, onAccepted: () -> Unit) {
  val ctx = LocalContext.current
  val scope = rememberCoroutineScope()
  var agreeTerms by remember { mutableStateOf(false) }
  var agreePrivacy by remember { mutableStateOf(false) }
  var agreeTransfer by remember { mutableStateOf(false) }
  var refused by remember { mutableStateOf(false) }
  // The document open on top of the gate, in the gate's own language, read from the app itself.
  var docTitle by remember { mutableStateOf("") }
  var docBody by remember { mutableStateOf("") }

  val arabic = gateArabic(prefs)
  // One line per language, chosen once: every string on this screen follows it, so the gate is never
  // half Arabic and half English.
  fun g(en: String, ar: String): String = if (arabic) ar else en

  if (docBody.isNotBlank()) {
    CompositionLocalProvider(LocalLayoutDirection provides if (arabic) LayoutDirection.Rtl else LayoutDirection.Ltr) {
      DocScreen(docBody, docTitle, g("Back", "رجوع"), onClose = { docBody = ""; docTitle = "" })
    }
    return
  }
  if (refused) { RefusedScreen(arabic, onBack = { refused = false }); return }

  val allThree = agreeTerms && agreePrivacy && agreeTransfer

  CompositionLocalProvider(LocalLayoutDirection provides if (arabic) LayoutDirection.Rtl else LayoutDirection.Ltr) {
  Column(Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text(g("Before you start", "قبل ما تبدأ"), fontSize = 24.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    // Sized to the words: a box that fills the screen under four lines reads like the text failed to load.
    Box(
      Modifier.fillMaxWidth().heightIn(max = 260.dp)
        .border(1.dp, Color(0xFFD9D2C0), RoundedCornerShape(10.dp))
        .verticalScroll(rememberScrollState()).padding(12.dp)
    ) {
      Text(bidiSafe(gateText(arabic)), fontSize = 15.sp, color = Color(0xFF2E2E2E))
    }
    // Three consents, each given on its own. None is ticked for anybody, and the cross-border transfer
    // is never folded into the other two.
    ConsentRow(agreeTerms, { agreeTerms = it }, g("I agree to the Terms of Use (version 1.3).", "أوافق على شروط الاستخدام (نسخة ١٫٣)."))
    ConsentRow(agreePrivacy, { agreePrivacy = it }, g("I agree to the Privacy Policy (version 1.2).", "أوافق على سياسة الخصوصية (نسخة ١٫٢)."))
    ConsentRow(agreeTransfer, { agreeTransfer = it },
      g("I agree that my data is transferred and stored outside Egypt, hosted on Supabase, and that the app shows ads through Google AdMob.",
        "أوافق على نقل بياناتي وتخزينها خارج مصر، والاستضافة على خدمة Supabase، والإعلانات عبر خدمة Google AdMob."))
    Button(
      onClick = {
        val at = System.currentTimeMillis()
        prefs.consentVersion = TERMS_VERSION
        prefs.consentAt = at
        // The language the person actually read the gate in. The same version numbers apply in both
        // languages; this says which words they agreed to.
        prefs.consentLang = if (arabic) "ar" else "en"
        // Everything the record has to carry, written on the phone first so a lost signal never loses it.
        prefs.consentRecord = org.json.JSONObject()
          .put("device_key", prefs.installId)
          .put("role", "tourist")
          .put("terms", TERMS_VERSION).put("privacy", PRIVACY_VER).put("gate", GATE_VER)
          .put("lang", if (arabic) "ar" else "en")
          .put("choice_terms", agreeTerms).put("choice_privacy", agreePrivacy).put("choice_transfer", agreeTransfer)
          .put("gate_sha256", gateTextSha256(arabic))
          .put("accepted_utc", at).put("app_version", appVersion(ctx))
          .put("device", android.os.Build.MODEL).toString()
        prefs.consentPending = true
        onAccepted()
        scope.launch {
          try {
            Api.recordConsentFull(prefs.installId, "tourist", TERMS_VERSION, PRIVACY_VER, GATE_VER, null,
              gateTextSha256(arabic), appVersion(ctx), android.os.Build.MODEL, at)
            prefs.consentPending = false
          } catch (e: Exception) { }
        }
      },
      enabled = allThree,
      colors = ButtonDefaults.buttonColors(containerColor = Gold, disabledContainerColor = Color(0xFFD9D2C0)),
      modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
    ) { Text(g("I agree and start", "أوافق وأبدأ"), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White) }
    // The documents themselves, inside the app, in the language on screen. The public copy stays for
    // anyone who wants to send it to someone else.
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
      TextButton(onClick = { docTitle = g("Terms of Use", "شروط الاستخدام"); docBody = termsText(arabic) }, modifier = Modifier.weight(1f)) {
        Text(g("Terms of Use", "شروط الاستخدام"), color = GoldDark, fontSize = 13.sp)
      }
      TextButton(onClick = { docTitle = g("Privacy Policy", "سياسة الخصوصية"); docBody = privacyText(arabic) }, modifier = Modifier.weight(1f)) {
        Text(g("Privacy Policy", "سياسة الخصوصية"), color = GoldDark, fontSize = 13.sp)
      }
    }
    TextButton(onClick = { openUrl(ctx, PUBLIC_TERMS_URL) }, modifier = Modifier.fillMaxWidth()) {
      Text(g("Terms and privacy (public copy)", "الشروط وسياسة الخصوصية (نسخة عامة)"), color = GoldDark, fontSize = 13.sp)
    }
    TextButton(onClick = { refused = true }, modifier = Modifier.fillMaxWidth()) {
      Text(g("I do not agree", "غير موافق"), color = Color(0xFF8B0000), fontSize = 15.sp)
    }
    // The build number is on screen so a screenshot proves which file is running, no log needed.
    Text(g("Version ", "الإصدار ") + "\u2066" + appVersion(ctx) + " (" + BuildConfig.VERSION_CODE + ")\u2069",
      fontSize = 12.sp, color = Color(0xFF8A8576), modifier = Modifier.fillMaxWidth().padding(top = 4.dp), textAlign = androidx.compose.ui.text.style.TextAlign.Center)
  }
  }
}

@Composable
private fun ConsentRow(checked: Boolean, onChange: (Boolean) -> Unit, label: String) {
  // The whole row toggles, not only the small box: this is a legal consent screen, and a label that
  // does nothing when tapped reads as a broken box. The row also carries the toggle state, so a
  // screen reader gets one target with a checked state instead of a stray box beside dead text.
  Row(
    Modifier
      .fillMaxWidth()
      .toggleable(value = checked, role = Role.Checkbox, onValueChange = onChange)
      .padding(vertical = 4.dp),
    verticalAlignment = Alignment.CenterVertically
  ) {
    Checkbox(checked = checked, onCheckedChange = null)
    Text(bidiSafe(label), fontSize = 14.sp, modifier = Modifier.padding(end = 4.dp))
  }
}

@Composable
fun RefusedScreen(arabic: Boolean, onBack: () -> Unit) {
  val ctx = LocalContext.current
  fun g(en: String, ar: String): String = if (arabic) ar else en
  CompositionLocalProvider(LocalLayoutDirection provides if (arabic) LayoutDirection.Rtl else LayoutDirection.Ltr) {
    Column(
      Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(24.dp),
      verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally
    ) {
      // The same sentence the gate carries, in the gate's language. The app is not usable without it, so
      // this screen never leaves the person without something to read.
      Text(g("Without your agreement the app cannot run, and we collect no data. You can read the terms and the privacy policy at any time.",
             "بدون موافقة لا يمكن تشغيل التطبيق، ولا نجمع أي بيانات. ويمكنك قراءة الشروط وسياسة الخصوصية في أي وقت."),
        fontSize = 17.sp, fontWeight = FontWeight.Bold, color = GoldDark)
      Spacer(Modifier.height(20.dp))
      Button(onClick = onBack, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
        Text(g("Read the terms", "اقرأ الشروط"), color = Color.White)
      }
      Spacer(Modifier.height(8.dp))
      TextButton(onClick = { (ctx as? Activity)?.finish() }, modifier = Modifier.fillMaxWidth()) {
        Text(g("Close the app", "اقفل التطبيق"), color = Color(0xFF8B0000))
      }
    }
  }
}

@Composable
fun DocScreen(body: String, title: String = "", backLabel: String = "", onClose: () -> Unit) {
  Column(Modifier.fillMaxSize().background(Sand).statusBarsPadding().navigationBarsPadding().padding(18.dp)) {
    if (title.isNotBlank()) {
      Text(title, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = GoldDark)
      Spacer(Modifier.height(10.dp))
    }
    Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState())) {
      Text(bidiSafe(body), fontSize = 14.sp, lineHeight = 22.sp)
      Spacer(Modifier.height(14.dp))
      Text(TERMS_SUPPORT_EMAIL, fontSize = 12.sp, color = Color(0xFF6A6A6A))
    }
    Spacer(Modifier.height(8.dp))
    Button(onClick = onClose, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
      Text(if (backLabel.isNotBlank()) backLabel else t("Back", "رجوع"), color = Color.White)
    }
  }
}
