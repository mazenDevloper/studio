# ودجات DriveCast على الشاشة الرئيسية

يعرض هذا الملف كل الودجات الموجودة في تطبيق أندرويد (`android-app`) وتطبيق آيفون (`ios-app`)، وما يقابل كل ودجة على المنصة الأخرى.

- **أندرويد:** كل ودجة تُرسم صورةً عبر `WidgetArt` بحجمها الحقيقي، وفوقها مناطق لمس. الكود في `Widgets.java` و`MediaBrowser.java` و`WidgetActionReceiver.java`.
- **آيفون:** ودجات WidgetKit مكتوبة بـ SwiftUI في `ios-app/Widgets/`، وتُجمع في `DriveCastWidgets.swift`.
- **مصدر البيانات (المنصتان):** ما ترسله الصفحة عبر `configure` و`updateWidgets`، إضافة إلى سلال JSONBin السحابية (master، القنوات، القرّاء، المواقيت، IPTV).
- **أزرار الودجة على iOS:** تعمل داخل الودجة نفسها على iOS 17 وما بعده عبر App Intents. أما الأزرار التي تحتاج المشغّل فتفتح التطبيق بالرابط `drivecast://cmd?...`، ثم تنفّذ الصفحة الأمر.

## الجدول

| الودجة | أندرويد | آيفون | ماذا تعرض / ماذا تفعل |
|---|---|---|---|
| الصلاة | PrayerWidget | PrayerWidget | الصلاة القادمة مع عدّاد للأذان ثم للإقامة، ومواقيت اليوم |
| شريط الصلوات | PrayerBarWidget | **PrayerBarWidget (جديد)** | صلوات اليوم متجاورة مع وقت الإقامة، وتُبرز الصلاة الحالية أو القادمة بعدّاد |
| اليوم | DayWidget | DayWidget | التاريخ الهجري والمناسبة، واسم اليوم بالكشيدة، والوقت، وعدّاد الصلاة القادمة |
| الساعة | ClockWidget | ClockWidget | ساعة الرئيسية |
| القمر | MoonWidget | MoonWidget | طور القمر، واللمس يبدّل بين الهجري والميلادي والطقس |
| المباريات | MatchesWidget | MatchesWidget | مباريات الفرق المفضلة مع الصفحات ‹ › وزر التحديث |
| الأذكار | AzkarWidget | AzkarWidget | أذكار الصباح أو المساء حسب الوقت، مع عدّاد لكل ذكر |
| المخطوطات | ManuscriptWidget | ManuscriptWidget | مخطوطات اللوحة بحبرها وخلفيتها، واللمس ينتقل إلى التالية |
| المشغّل | MediaWidget | **MediaWidget (جديد)** | ما يعمل الآن مع ⏮ ⏯ ⏭ |
| القرآن | QuranWidget | **QuranWidget (جديد)** | قارئ وسورة يتغيّران بالأزرار، و▶ يفتح التلاوة. أندرويد يشغّلها بمشغّل أصلي، وآيفون يفتحها في يوتيوب |
| الشاشات | ScreensWidget | **ScreensWidget (جديد)** | أيقونة لكل شاشة: الرئيسية، المباريات، IPTV، الوسائط، القرآن، الأذكار، الإعدادات، والمايك |
| البحث | SearchWidget | **SearchWidget (جديد)** | أندرويد: البحث والنتائج داخل الودجة. آيفون: يفتح البحث في التطبيق أو المايك، لأن ودجات iOS لا تقبل الكتابة |
| المحفوظات | SavedWidget | **SavedWidget (جديد)** | الفيديوهات المحفوظة فردياً، وتُشغَّل باللمس |
| IPTV | IptvWidget | **IptvWidget (جديد)** | قنوات IPTV المفضلة، وتُشغَّل باللمس (أمر `iptv` في الصفحة) |
| الوسائط | MediaHomeWidget | **MediaHomeWidget (جديد)** | استكمال المشاهدة، ونخبة القرّاء، والاشتراكات |
| المجلدات | FoldersWidget | FoldersWidget | مجلدات الفيديو والأكثر مشاهدة |
| القرّاء (عرضي / طولي) | RecitersWidget / RecitersVWidget | RecitersWidget (متوسط = صف، كبير = عمود) | القارئ ثم السورة |
| الاشتراكات (عرضي / طولي) | ChannelsWidget / ChannelsVWidget | ChannelsWidget (متوسط = صف، كبير = عمود) | القنوات، والمميّزة ★ أولاً |
| المايك والجزر | ControlsWidget | ControlsWidget | المايكروفون، وإظهار الجزر أو إخفاؤها |
| المساعد | AssistantWidget | AssistantWidget | صورتك أو الميموجي، واللمس يفتح المساعد الصوتي |
| الرادار | MapWidget | — | خريطة عائمة فوق التطبيقات. لا تُنقل إلى iOS لأنه لا يسمح بنوافذ فوق التطبيقات الأخرى |
| ابدأ الجزيرة | — | StartIslandWidget + أزرار مركز التحكم | خاصة بآيفون: تشغيل Live Activity |

## ملاحظات على النقل إلى iOS

- **ودجة المشغّل:** تقرأ `nowPlaying` من مجلد App Group المشترك. عند التثبيت الجانبي (Sideloadly أو AltStore) قد لا يعمل المجلد المشترك، فتعرض الودجة «لا شيء يعمل الآن». يمكن معرفة ذلك من `appGroupWorks` في `getStatus`.
- **صفحات ‹ › والأزرار داخل الودجة:** تحتاج iOS 17. على iOS 16 تفتح الودجة التطبيق فقط.
- **المعاينات:** تطبيق `Snapshots` في CI يرسم الودجات الجديدة أيضاً، في ملفات `widget-media-*` و`widget-quran-*` و`widget-screens-*` و`widget-prayerbar-medium` و`widget-search-*` و`widget-saved-*` و`widget-iptv-*` و`widget-mediahome-large`.
