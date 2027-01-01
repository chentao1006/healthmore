"""Localized editorial content. Add a new post to POSTS with all site locales."""
BLOG = {
 'zh-Hans': ('博客','关于健康记录的实用文章','记录方法、数据整理和衡记使用技巧。','阅读文章','返回博客'),
 'zh-Hant': ('部落格','健康紀錄實用文章','紀錄方法、資料整理和衡記使用技巧。','閱讀文章','返回部落格'),
 'en': ('Blog','Practical articles on health records','Recordkeeping methods, data organization and HealthMore tips.','Read article','Back to blog'),
 'ja': ('ブログ','健康記録の実践記事','記録方法、データ整理、HealthMoreの使い方。','記事を読む','ブログに戻る'),
 'ko': ('블로그','건강 기록을 위한 실용적인 글','기록 방법, 데이터 정리 및 HealthMore 활용 팁.','글 읽기','블로그로 돌아가기'),
 'de': ('Blog','Praktische Artikel zur Gesundheitsdokumentation','Tipps zum Erfassen und Organisieren von Daten mit HealthMore.','Artikel lesen','Zurück zum Blog'),
 'fr': ('Blog','Articles pratiques sur le suivi de santé','Conseils de saisie, d’organisation des données et d’utilisation de HealthMore.','Lire l’article','Retour au blog'),
 'es': ('Blog','Artículos prácticos sobre registros de salud','Consejos de registro, organización de datos y uso de HealthMore.','Leer artículo','Volver al blog'),
 'it': ('Blog','Articoli pratici sui dati di salute','Consigli per registrare, organizzare e consultare i dati con HealthMore.','Leggi l’articolo','Torna al blog'),
}
POSTS = {
 'organize-lab-results': {
  'date':'2027-01-01',
  'locales':{
 'zh-Hans': ('如何把分散的化验单整理成健康记录','保留原始指标名称、数值、单位与日期，让不同时间的报告更容易回顾。',[
 ('从原始报告开始','把每次报告上的检查日期、项目名称、数值和单位一起记下来。报告上若有检测方法或参考区间，也应该保留原件以便查阅。不确定某项缩写的含义时，不要凭猜测录入其他指标。'),
 ('不要仅凭名称把数值混在一起','同名检查可能使用不同单位或检测方法，名称相近的两项也未必代表同一指标。保留各自的原始记录；不要把不同单位、不同检测方法的数值直接当成可以对比的趋势。'),
 ('建立持续可回顾的记录','衡记提供补充指标及自定义指标；可按日期录入项目数值，也可以在详情查看历史趋势。先从自己确实有报告的项目开始，不必把所有空白指标都填满。'),
 ('保留报告与专业解读','记录和图表便于回顾，但不能代替原始化验单或专业医疗判断。有报告的问题时，带上原始报告咨询医疗专业人员。')]),
 'zh-Hant': ('如何將分散的檢驗報告整理成健康紀錄','保留原始指標名稱、數值、單位與日期，讓不同時間的報告更容易回顧。',[
 ('從原始報告開始','記下每份報告上的檢查日期、項目名稱、數值及單位。若報告有檢測方法或參考區間，也應保留原件以供查閱。不清楚縮寫時，不要憑猜測改成其他指標。'),
 ('不要只憑名稱混合數值','同名檢查可能採用不同單位或檢測方法，名稱相近的項目也不一定是同一指標。保留各自原始紀錄，不要直接把不同單位或方法的數值視為可比較的趨勢。'),
 ('建立可以持續回顧的紀錄','衡記提供補充指標及自訂指標，可按日期輸入數值，並在詳情查看歷史趨勢。從自己已有報告的項目開始即可，不必填滿所有空白指標。'),
 ('保留報告與專業解讀','紀錄和圖表有助回顧，但不能取代原始檢驗報告或專業醫療判斷。對報告有疑問時，帶著原始報告諮詢醫療專業人員。')]),
 'en': ('How to organize separate lab reports into a health record','Keep original measurement names, values, units and dates so reports from different times are easier to revisit.',[
 ('Start with the original report','Record the test date, exact measurement name, value and unit together. Keep the original report for details such as the testing method or reference interval. If an abbreviation is unclear, do not guess which metric it belongs to.'),
 ('Do not combine results by name alone','Tests with similar names are not necessarily the same measurement. Even the same test name may use different units or methods. Preserve the separate original readings rather than treating values from different units or methods as one directly comparable trend.'),
 ('Build a record you can revisit','HealthMore offers supplemental and custom metrics. Enter the values from your reports with their dates, then open a metric to revisit its history and trend. Start with tests you actually have rather than trying to fill every empty metric.'),
 ('Keep the reports and professional interpretation','Records and charts are useful for reviewing information, but they do not replace the original lab report or clinical judgment. Bring the original report to a health professional when you have questions about your results.')]),
 'ja': ('別々の検査報告書を一つの健康記録に整理する方法','検査名、数値、単位、日付を元のまま残すと、異なる時期の報告書を振り返りやすくなります。',[
 ('元の報告書から始める','検査日、項目名、数値、単位をまとめて記録します。検査方法や基準範囲を確認できるように、元の報告書も保管します。略語の意味が不明なら、推測で別の項目に入力しないでください。'),
 ('名前だけで数値をまとめない','同じ名前でも単位や測定方法が異なる場合があります。異なる単位や方法の数値を、そのまま比較できる一つの推移として扱わず、元の記録を個別に保管しましょう。'),
 ('振り返りやすい記録を作る','HealthMoreでは補足項目とカスタム項目を利用でき、日付と値を入力し、詳細から履歴や推移を確認できます。すべてを埋める必要はなく、実際に報告書がある項目から始めましょう。'),
 ('報告書と専門家の判断を大切に','記録やグラフは振り返りに役立ちますが、元の報告書や専門家の医学的判断の代わりにはなりません。結果に疑問があれば元の報告書を持参し、医療専門家に相談してください。')]),
 'ko': ('흩어진 검사 결과지를 건강 기록으로 정리하는 방법','원래의 검사 이름, 수치, 단위, 날짜를 함께 남기면 여러 시기의 결과를 다시 확인하기 쉽습니다.',[
 ('원본 결과지에서 시작하기','검사 날짜, 항목의 정확한 이름, 수치와 단위를 함께 기록하세요. 검사 방법과 참고 범위를 확인할 수 있도록 원본도 보관합니다. 약어의 뜻을 모른다면 다른 지표를 추측해서 입력하지 않습니다.'),
 ('이름만 보고 수치를 합치지 않기','같은 이름의 검사도 단위나 측정 방법이 다를 수 있습니다. 이름이 비슷하다고 같은 항목인 것도 아닙니다. 서로 다른 단위나 방법의 수치를 곧바로 비교 가능한 추세로 취급하지 말고 원래 기록을 각각 남기세요.'),
 ('다시 볼 수 있는 기록 만들기','HealthMore에서는 보충 지표와 사용자 지정 지표를 사용할 수 있으며 날짜별 수치를 입력하고 상세 화면에서 기록과 추세를 확인할 수 있습니다. 모든 빈 항목을 채우기보다 실제 결과지가 있는 항목부터 시작하세요.'),
 ('원본과 전문가의 판단 보존하기','기록과 그래프는 자료를 돌아보는 데 도움을 주지만 원본 검사 결과나 전문적인 의학적 판단을 대신하지 않습니다. 결과에 궁금한 점이 있다면 원본을 의료 전문가에게 보여 주세요.')]),
 'de': ('So ordnen Sie einzelne Laborberichte in einer Gesundheitsakte','Bewahren Sie ursprüngliche Messwertnamen, Werte, Einheiten und Daten auf, um Berichte später leichter wiederzufinden.',[
 ('Vom Originalbericht ausgehen','Notieren Sie Untersuchungstag, genaue Bezeichnung, Wert und Einheit gemeinsam. Bewahren Sie den Originalbericht für Angaben wie Messmethode und Referenzbereich auf. Raten Sie bei unklaren Abkürzungen nicht, welcher Messwert gemeint ist.'),
 ('Werte nicht allein nach Namen zusammenfassen','Gleichnamige Untersuchungen können unterschiedliche Einheiten oder Messmethoden verwenden. Bewahren Sie die Einzelwerte auf, statt Werte aus unterschiedlichen Einheiten oder Verfahren als direkt vergleichbaren Verlauf zu behandeln.'),
 ('Eine nachvollziehbare Dokumentation aufbauen','HealthMore bietet ergänzende und benutzerdefinierte Messgrößen. Erfassen Sie Werte mit Datum und betrachten Sie anschließend den Verlauf in der Detailansicht. Beginnen Sie mit tatsächlich vorliegenden Berichten; nicht jedes Feld muss ausgefüllt werden.'),
 ('Befunde und fachliche Beurteilung erhalten','Aufzeichnungen und Diagramme sind hilfreich beim Nachschlagen, ersetzen aber weder den Originalbericht noch medizinische Fachbeurteilung. Bei Fragen bringen Sie den Originalbericht zu einer medizinischen Fachkraft mit.')]),
 'fr': ('Comment organiser ses résultats de laboratoire dans un dossier de santé','Conservez les noms d’origine, valeurs, unités et dates pour retrouver facilement les résultats au fil du temps.',[
 ('Partir du compte rendu original','Notez ensemble la date, le nom exact du test, la valeur et l’unité. Gardez le compte rendu original pour consulter la méthode de mesure et les intervalles de référence. Si une abréviation est inconnue, ne choisissez pas un indicateur au hasard.'),
 ('Ne pas regrouper les valeurs sur le seul nom','Des tests de même nom peuvent utiliser des unités ou méthodes différentes. Des noms proches ne désignent pas forcément la même mesure. Conservez chaque relevé original sans traiter des valeurs provenant de méthodes ou unités différentes comme une tendance directement comparable.'),
 ('Créer un dossier facile à consulter','HealthMore propose des indicateurs complémentaires et personnalisés. Saisissez les valeurs datées, puis consultez leur historique et leur tendance dans la fiche correspondante. Commencez par les analyses dont vous disposez plutôt que de remplir tous les champs.'),
 ('Conserver les documents et l’avis professionnel','Les relevés et graphiques facilitent la consultation mais ne remplacent ni le compte rendu ni le jugement clinique. Si vous avez des questions, présentez le document original à un professionnel de santé.')]),
 'es': ('Cómo organizar resultados de laboratorio en un registro de salud','Conserva los nombres originales, valores, unidades y fechas para consultar informes de distintos momentos.',[
 ('Empieza por el informe original','Anota juntos la fecha de la prueba, el nombre exacto, el valor y la unidad. Guarda el informe original para consultar el método de medición o los intervalos de referencia. Si no entiendes una abreviatura, no adivines qué indicador corresponde.'),
 ('No agrupes valores solo por su nombre','Las pruebas con nombres iguales pueden utilizar unidades o métodos distintos. Los nombres similares tampoco garantizan que sean la misma medición. Conserva las lecturas originales por separado en vez de tratarlas como una tendencia directamente comparable.'),
 ('Construye un registro que puedas revisar','HealthMore ofrece indicadores complementarios y personalizados. Introduce los valores de tus informes junto con sus fechas y consulta el historial y las tendencias en la ficha del indicador. Empieza por las pruebas que ya tienes, sin rellenar todos los campos vacíos.'),
 ('Conserva los informes y la valoración profesional','Los registros y gráficos facilitan la consulta, pero no sustituyen al informe original ni al criterio clínico. Si tienes dudas sobre los resultados, lleva el documento original a un profesional sanitario.')]),
 'it': ('Come organizzare i referti di laboratorio in un registro di salute','Conserva nomi originali, valori, unità e date per consultare facilmente i risultati nel tempo.',[
 ('Parti dal referto originale','Annota insieme data dell’esame, nome esatto, valore e unità. Conserva il referto originale per consultare il metodo di misurazione e l’intervallo di riferimento. Se non conosci un’abbreviazione, non scegliere un indicatore per ipotesi.'),
 ('Non unire i valori soltanto per nome','Esami con lo stesso nome possono utilizzare unità o metodi differenti. Nomi simili non indicano necessariamente la stessa misura. Conserva separatamente i dati originali, senza considerare valori con unità o metodi diversi come una tendenza direttamente confrontabile.'),
 ('Crea un registro facile da rileggere','HealthMore offre indicatori aggiuntivi e personalizzati. Inserisci i valori con le relative date e consulta lo storico e l’andamento nella scheda dell’indicatore. Inizia dai referti che possiedi, senza riempire tutti i campi vuoti.'),
 ('Conserva i referti e la valutazione professionale','Registri e grafici facilitano la consultazione, ma non sostituiscono il referto originale o il giudizio clinico. Se hai domande sui risultati, porta il documento originale a un professionista sanitario.')]),
  }
 }
}
CORE_PAGES = ['', 'guide/', 'privacy/', 'support/', 'lab-results/']
PAGES = CORE_PAGES + ['blog/'] + [f'blog/{slug}/' for slug in POSTS]
# Search descriptions identify the section and its actual editorial subject.
BLOG_SEO = {
 'zh-Hans':'衡记博客，分享化验单整理、健康指标记录、历史数据回顾与补充、自定义指标等实用方法。',
 'zh-Hant':'衡記部落格，分享檢驗報告整理、健康指標紀錄、歷史資料回顧，以及補充與自訂指標的實用方法。',
 'en':'Read the HealthMore blog for practical guides to organizing lab reports, logging health measurements and reviewing your recorded data.',
 'ja':'HealthMoreのブログ。検査報告書の整理、健康指標の記録、補足項目やカスタム項目の使い方、履歴の振り返りを紹介します。',
 'ko':'HealthMore 블로그에서 검사 결과 정리, 건강 지표 기록, 보충 및 사용자 지정 지표 활용과 기록 확인 방법을 살펴보세요.',
 'de':'Im HealthMore-Blog finden Sie praktische Anleitungen zum Ordnen von Laborbefunden, Erfassen von Gesundheitswerten und Nachschlagen Ihrer Daten.',
 'fr':'Retrouvez sur le blog HealthMore des conseils pour organiser vos résultats de laboratoire, saisir vos indicateurs et consulter vos données de santé.',
 'es':'En el blog de HealthMore encontrarás guías para organizar resultados de laboratorio, registrar indicadores y consultar tus datos de salud.',
 'it':'Nel blog di HealthMore trovi guide pratiche per organizzare i referti di laboratorio, registrare gli indicatori e consultare i tuoi dati di salute.',
}
def metadata(locale, path):
    if path == 'blog/':
        label,title,_,_,_ = BLOG[locale]
        title=label+('：' if locale.startswith('zh') else ' – ')+title
        desc=BLOG_SEO[locale]
    else:
        title,desc,_ = POSTS[path.split('/')[1]]['locales'][locale]
    return title,desc,title

# Listing abstracts are editorial copy, distinct from the compact SEO description.
# Every post has a complete localized abstract; the website test enforces its length.
POSTS['organize-lab-results']['abstracts'] = {
 'zh-Hans': '体检、门诊和复查的化验单往往散落在不同的纸质报告或电子文件里。等到下次需要回顾时，除了寻找文件，还要逐一辨认检查项目、日期和数值。本文介绍一种实际可行的整理方法：首先从原始报告提取完整项目名称、检测日期、数值和单位，保留报告原件及其检测方法、参考区间等信息；然后按项目把多次检查建立为独立的历史记录。特别需要注意，相似的检查名称未必对应同一指标，单位或方法不同的结果也不能直接合并为一条可比较的趋势。衡记的补充及自定义指标可以帮助把实际已有的检查数值按日期录入，随时查阅历史图表，无需逐项填满没有数据的空白指标。建议先从自己经常收到的报告里选择几项开始，形成可以持续维护的个人记录；图表仅用于整理与回顾，原始报告和专业解读仍应保留。',
 'zh-Hant': '健檢、門診及複查的檢驗報告往往分散在不同的紙本或電子文件裡。下次需要回顧時，除了尋找文件，還得逐一辨認檢查項目、日期和數值。本文介紹一種實際可行的整理方法：先從原始報告提取完整項目名稱、檢查日期、數值和單位，保留報告原件、檢測方法和參考區間等資訊；接著依照項目整理多次檢查，建立各自的歷史紀錄。特別應留意，名稱相近的檢查不一定是同一指標，單位或方法不同的結果也不能直接合併成一條可比較的趨勢。衡記的補充與自訂指標可以協助把實際已有的檢查數值按日期輸入，隨時查閱歷史圖表，不必逐項填滿沒有資料的空白指標。建議先從自己經常取得的報告選擇幾項開始，形成能持續維護的個人紀錄；圖表僅用於整理和回顧，仍應保留原始報告及專業解讀。',
 'en': 'Lab reports from routine checkups, appointments and follow-up tests often end up in separate paper folders, downloaded documents and patient portals. Finding the relevant result later may involve reopening several files and checking dates, measurement names and units by hand. This article introduces a practical approach to organizing those measurements without losing the context of the original results. Start by recording the exact test name, date, value and unit together, and keep the source report, including its method and reference interval when provided. Then build a separate history for each measurement. Similar names do not necessarily identify the same test, and values from different units or methods should not be combined into a supposedly comparable trend. With HealthMore’s supplemental and custom metrics, you can enter the dated readings you actually have and revisit their history in one place, without filling every blank field. Begin with a handful of common items and build a sustainable record over time. Records and charts help with organization, but do not replace professional interpretation.',
 'ja': '健診や外来、再検査の結果は紙の報告書、電子ファイル、患者向けサイトなどに分かれて保存されがちです。後になって結果を確認する際には、複数の書類を探し、日付や検査項目、数値、単位を一つずつ照合する必要があります。この記事では、元の報告書の情報を失わずに、検査結果を実用的な健康記録に整理する方法を紹介します。まず正確な項目名、検査日、数値、単位を一緒に記録し、検査方法や基準範囲を確認できる原本も保管します。次に項目ごとの履歴を作ります。似た名前の項目が同じ検査とは限らず、単位や方法が異なる数値を直接一つの推移にまとめることは避けます。HealthMoreの補足項目やカスタム項目を使えば、実際に得られた検査値だけを日付とともに入力し、履歴を見返せます。すべての空欄を埋めるのではなく、よく受ける検査から始めましょう。記録やグラフは整理のためのものであり、元の報告書や医療専門家の判断を代替するものではありません。',
 'ko': '건강검진, 외래 진료, 추적 검사의 결과지는 종이 문서나 전자 파일, 환자용 웹사이트 등에 나뉘어 보관되기 쉽습니다. 나중에 결과를 다시 보려면 여러 파일을 열고 검사 날짜, 이름, 수치와 단위를 하나씩 확인해야 합니다. 이 글은 원본 결과의 맥락을 잃지 않으면서 검사 자료를 실용적인 건강 기록으로 정리하는 방법을 소개합니다. 먼저 정확한 검사명과 날짜, 수치, 단위를 함께 기록하고 검사 방법이나 참고 범위를 확인할 수 있도록 원본을 보관합니다. 이후 검사 항목별로 독립적인 기록을 쌓습니다. 이름이 비슷하다고 같은 검사인 것은 아니며 단위나 측정 방법이 다른 값을 바로 하나의 비교 가능한 추세로 합치지 않습니다. HealthMore의 보충 지표와 사용자 지정 지표를 이용하면 실제로 받은 결과만 날짜와 함께 입력하고 기록과 추세를 다시 확인할 수 있습니다. 모든 빈 지표를 채울 필요 없이 자주 검사하는 몇 가지 항목부터 시작하세요. 기록과 그래프는 자료 정리와 회고를 위한 것이며 원본 검사 결과나 전문적인 의학적 판단을 대신하지 않습니다.',
 'de': 'Laborbefunde aus Vorsorgeuntersuchungen, Arztterminen und Kontrolluntersuchungen verteilen sich oft auf Papierordner, heruntergeladene Dokumente und Patientenportale. Wer später einen bestimmten Wert nachschlagen möchte, muss womöglich mehrere Dateien öffnen und Bezeichnungen, Datum und Einheiten einzeln prüfen. Dieser Artikel erläutert, wie Sie solche Messwerte übersichtlich dokumentieren, ohne wichtige Informationen aus dem Originalbericht zu verlieren. Erfassen Sie zunächst den genauen Namen der Untersuchung, das Datum, den Wert und die Einheit gemeinsam. Bewahren Sie den ursprünglichen Befund mit Angaben zu Messmethode und Referenzbereich auf. Legen Sie anschließend für jede Messgröße einen eigenen Verlauf an. Ähnliche Namen kennzeichnen nicht unbedingt dieselbe Untersuchung; Werte aus unterschiedlichen Einheiten oder Methoden sollten nicht ohne Weiteres zu einem vergleichbaren Verlauf zusammengeführt werden. Mit den ergänzenden und benutzerdefinierten Messgrößen in HealthMore können Sie vorhandene Ergebnisse datieren und später wieder aufrufen, ohne jedes leere Feld ausfüllen zu müssen. Beginnen Sie mit wenigen regelmäßig untersuchten Werten und erweitern Sie Ihren persönlichen Bestand nach und nach. Aufzeichnungen erleichtern die Übersicht, ersetzen aber weder Originalbefunde noch eine medizinische Fachbeurteilung.',
 'fr': 'Les résultats des bilans de routine, des consultations et des examens de suivi se retrouvent souvent dispersés entre des dossiers papier, des documents téléchargés et des portails de patients. Pour retrouver une mesure, il faut parfois rouvrir plusieurs documents et vérifier les dates, les noms et les unités. Cet article propose une méthode pratique pour organiser ces informations sans perdre le contexte du compte rendu original. Commencez par noter ensemble le nom exact du test, sa date, sa valeur et son unité. Conservez le document source avec la méthode de mesure et l’intervalle de référence, lorsqu’ils sont indiqués. Créez ensuite un historique distinct pour chaque indicateur. Des noms proches ne désignent pas toujours le même examen ; ne réunissez pas les valeurs de méthodes ou d’unités différentes en une tendance directement comparable. Avec les indicateurs complémentaires et personnalisés de HealthMore, vous pouvez saisir uniquement les mesures réellement disponibles et consulter leur évolution. Il n’est pas nécessaire de remplir tous les champs : commencez par quelques examens courants. Le suivi facilite l’organisation, mais ne remplace pas l’interprétation d’un professionnel de santé.',
 'es': 'Los resultados de los controles rutinarios, las consultas y las pruebas de seguimiento suelen quedar repartidos entre carpetas de papel, documentos descargados y portales de pacientes. Para encontrar un valor meses después, quizá tengas que abrir varios archivos y comprobar fechas, nombres y unidades uno por uno. Este artículo explica un método práctico para ordenar los resultados sin perder el contexto del informe original. Empieza registrando juntos el nombre exacto de la prueba, la fecha, el valor y la unidad. Guarda el informe con los detalles del método de medición y el intervalo de referencia, si están disponibles. Después, crea un historial independiente para cada indicador. Los nombres similares no siempre corresponden a la misma prueba; no combines valores obtenidos con unidades o métodos distintos como si fueran directamente comparables. Con los indicadores complementarios y personalizados de HealthMore puedes introducir los resultados que realmente tienes y consultar su historial. No necesitas rellenar todos los campos: comienza con unas pocas pruebas habituales. El registro facilita la organización y la consulta, pero no sustituye el informe original ni la valoración de un profesional sanitario.',
 'it': 'I risultati dei controlli periodici, delle visite e degli esami di monitoraggio finiscono spesso in cartelle cartacee, documenti scaricati e portali sanitari diversi. Per ritrovare un valore a distanza di tempo può essere necessario riaprire più documenti e verificare singolarmente date, nomi e unità. Questo articolo propone un metodo pratico per organizzare i risultati senza perdere il contesto del referto originale. Annota insieme il nome esatto dell’esame, la data, il valore e l’unità. Conserva il referto con le informazioni sul metodo di misurazione e sull’intervallo di riferimento, quando presenti. Crea quindi uno storico distinto per ogni indicatore: nomi simili non identificano sempre lo stesso esame e valori ottenuti con unità o metodi diversi non andrebbero riuniti in un andamento direttamente confrontabile. Grazie agli indicatori aggiuntivi e personalizzati di HealthMore puoi registrare soltanto i risultati effettivamente disponibili e consultarne lo storico. Non occorre compilare tutti i campi: inizia da pochi esami ricorrenti. Grafici e registrazioni facilitano la consultazione, ma non sostituiscono i referti originali o la valutazione di un professionista sanitario.',
}
DOWNLOAD_CTA = {
 'zh-Hans': '想把自己的健康记录整理得更清楚？选择适合你设备的下载方式。Android 用户也可以直接下载 APK。',
 'zh-Hant': '想把自己的健康紀錄整理得更清楚？選擇適合你裝置的下載方式。Android 使用者亦可直接下載 APK。',
 'en': 'Ready to organize your own health records? Choose the download option for your device. Android users can also download the APK directly.',
 'ja': '健康記録を整理してみませんか？お使いの端末に合ったダウンロード方法を選んでください。Androidでは APK も直接ダウンロードできます。',
 'ko': '건강 기록을 정리해 보세요. 기기에 맞는 다운로드 방법을 선택하세요. Android에서는 APK를 직접 다운로드할 수도 있습니다.',
 'de': 'Möchten Sie Ihre eigenen Gesundheitsdaten besser organisieren? Wählen Sie den passenden Download für Ihr Gerät. Unter Android können Sie die APK auch direkt herunterladen.',
 'fr': 'Envie de mieux organiser vos données de santé ? Choisissez le téléchargement adapté à votre appareil. Sur Android, vous pouvez aussi télécharger directement l’APK.',
 'es': '¿Quieres organizar mejor tus registros de salud? Elige la opción de descarga para tu dispositivo. En Android también puedes descargar directamente el APK.',
 'it': 'Vuoi organizzare meglio i tuoi dati di salute? Scegli il download adatto al tuo dispositivo. Su Android puoi anche scaricare direttamente l’APK.',
}
