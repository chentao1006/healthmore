# -*- coding: utf-8 -*-
# Six localized site and README strings based on implemented features.
L = {'zh-Hans': {'lang': 'zh-Hans',
             'label': '简体中文',
             'name': '健康集',
             'nav': ['首页', '使用指南', '隐私声明', '帮助与支持'],
             'headline': '补全系统健康没有记录的指标。',
             'intro': '尿酸、肌酐、肝功能、血脂……手动补充系统健康中缺少或不便录入的体检与化验数值，也可连接 Apple 健康或 Health Connect，集中查看已有记录和长期趋势。',
             'status': '个人健康化验记录',
             'cta': '了解如何使用',
             'feature_title': '为体检与化验报告而设计',
             'features': [('101 个预置指标', '涵盖肝肾功能、血脂等分类，按名称或缩写搜索。系统健康里不方便记录的数值，也可以创建自定义指标。'),
                          ('连接系统健康',
                           '可选择连接 Apple 健康（iOS）或 Health Connect（Android），经授权读取支持的指标，将已有记录与手动记录一同查看。'),
                          ('历史与趋势', '用日、周、月、半年和年视图回看趋势，查看或编辑每条原始记录。'),
                          ('数据由你掌控', '无需账号，数据留在设备上。可手动导出加密备份并在另一设备合并导入。')],
             'gallery': '看见每一次变化',
             'gallerynote': '示例数据，仅供展示。',
             'captions': ['指标摘要', '尿酸趋势', '化验指标分类', '加密备份'],
             'guide': [('连接系统健康',
                        '首次打开可选择连接或跳过。在系统授权界面选择允许读取的数据类型，也可在设置中重新授权或刷新。只读取受支持且已授权的数据，系统版本、授权和已有数据会影响显示结果。'),
                       ('选择指标', '在「浏览」中搜索尿酸、肌酐、ALT 等化验项目，或创建自己的数值指标并指定单位。'),
                       ('添加记录', '点击指标的添加按钮，填写数值、单位、时间和备注。置顶后可从摘要快速添加。'),
                       ('回看数据', '打开指标详情，切换趋势时间范围，查看历史、编辑或删除记录。'),
                       ('备份和迁移',
                        '在摘要的设置中打开导入与导出。选择加密 .healthset 备份并设置密码；把文件存放到可访问的位置。新设备选择文件导入，输入密码，预览并确认合并。')],
             'privacy': [('范围', '本声明适用于陈涛（网遐）开发的健康集（HealthSet，应用标识 cc.ct106.healthset）及其官网。'),
                         ('本地数据', '应用在本机保存用户输入的指标定义、测量值、单位、时间、备注及显示偏好。不要求注册账号；无广告 SDK，不向开发者服务器发送这些健康记录。'),
                         ('系统健康数据和权限',
                          '可选连接 Apple 健康或 Health '
                          'Connect，只读取你授权的受支持健康数据，例如身体测量、心率、血压、活动、睡眠和血糖。平台数据仅在设备内存中用于展示，不写入健康平台，不复制进应用本地数据库，不上传开发者服务器。可在系统设置中撤销授权。当前无 '
                          'iCloud 或跨平台自动同步。Android 禁用应用自动备份；iOS 系统级备份取决于系统设置。系统文件选择器仅访问你选择的文件。'),
                         ('导入与导出',
                          '加密 .healthset 文件使用 AES-256-GCM，密码由你保管且无法由开发者重置。本地记录（手动录入或导入）可导出或备份；由 Apple 健康或 '
                          'Health Connect 读取的记录不纳入文件。JSON、CSV 和 Markdown '
                          '为明文，请谨慎存储或分享。若自行选择云盘等服务存放文件，其处理受该服务政策约束。'),
                         ('匿名使用统计',
                          '默认启用匿名使用统计，可在应用设置中关闭以停止新的统计。自托管 AppStats '
                          '仅接收启动和每日活跃事件及其时间、随机进程会话、应用版本和构建号、平台、调试标志与协议版本，不包含任何健康指标、数值、记录、权限状态、导出内容、设备型号或持久设备/用户标识。服务端为估算使用人数，按应用与日期对连接 '
                          'IP 进行匿名哈希，不保存原始 IP。'),
                         ('管理和删除',
                          '你可在应用中编辑、删除记录。卸载可能移除设备本地应用数据；系统备份与手动导出的文件需另行管理。开发者无远程副本可查询或删除。 '
                          '系统健康记录需在原平台或来源应用管理；健康集仅读取，不会编辑或删除原记录。可通过系统设置撤销读取权限。'),
                         ('官网', '本站不嵌入分析或第三方追踪脚本，不要求输入健康资料。托管服务可能按其政策处理必要的网络请求信息。'),
                         ('联系与变更', '如有隐私疑问，可通过开发者主页联系。功能或处理方式改变时，本声明将在对应版本上线前更新。')],
             'faq': [('可以自动同步吗？',
                      '可在授权后读取 Apple 健康或 Health Connect 已有且受支持的记录；读取并非跨平台同步。手动记录可通过加密文件在 iOS 和 Android '
                      '之间交换，导入仅合并、不覆盖已有记录。'),
                     ('文件密码丢失怎么办？', '无法通过开发者找回。请单独保管密码与备份文件。'),
                     ('能用于诊断吗？', '健康集是个人记录工具，不提供诊断、治疗建议或医学判断。'),
                     ('支持哪些语言和系统？', '简体中文、繁体中文、英语、日语、韩语和德语。支持 iOS 17 及以上、Android 10 及以上。'),
                     ('如何反馈问题？', '通过开发者主页联系，并说明设备型号、系统版本、问题步骤。请勿发送真实健康数据或解密密码。')],
             'dev': '开发与构建',
             'test': '测试与数据约定',
             'readme': '当前为离线开发原型，尚未发布。 匿名使用统计默认开启，可在设置中关闭；不会上传健康记录。',
             'contact': '开发者主页',
             'notice': '仅用于个人记录，不提供医学诊断或治疗建议。',
             'hero_privacy': ('数据只留在设备上', '无需账号，不上传健康记录；手动录入的数据可自行导出加密备份。', '指标摘要', '长期趋势')},
 'zh-Hant': {'lang': 'zh-Hant',
             'label': '繁體中文',
             'name': '健康集',
             'nav': ['首頁', '使用指南', '隱私聲明', '幫助與支援'],
             'headline': '補全系統健康未記錄的指標。',
             'intro': '尿酸、肌酐、肝功能、血脂……手動補足系統健康中缺少或不易輸入的健檢與化驗數值，也可連接 Apple 健康或 Health Connect，集中檢視既有紀錄與長期趨勢。',
             'status': '個人健康化驗記錄',
             'cta': '了解如何使用',
             'feature_title': '為健檢與化驗報告而設計',
             'features': [('101 個預設指標', '涵蓋肝腎功能、血脂等分類，按名稱或縮寫搜尋，也可建立自訂指標，補足系統健康不便記錄的數值。'),
                          ('連接系統健康',
                           '可選擇連接 Apple 健康（iOS）或 Health Connect（Android），經授權讀取支援的指標，將既有記錄與手動記錄一同檢視。'),
                          ('歷史與趨勢', '透過日、週、月、半年及年檢視趨勢，查看或編輯每筆原始記錄。'),
                          ('資料由你掌控', '無須帳號，資料留在裝置上。可手動匯出加密備份，並在另一裝置合併匯入。')],
             'gallery': '看見每一次變化',
             'gallerynote': '示例資料，僅供展示。',
             'captions': ['指標摘要', '尿酸趨勢', '化驗指標分類', '加密備份'],
             'guide': [('連接系統健康', '首次開啟時可選擇連接或略過。於系統授權畫面選擇允許讀取的資料類型，也可在設定中重新授權或更新。系統版本、授權和既有資料會影響顯示結果。'),
                       ('選擇指標', '在「瀏覽」中搜尋尿酸、肌酐、ALT 等化驗項目，或建立自訂數值指標並指定單位。'),
                       ('新增記錄', '點擊指標的新增按鈕，填寫數值、單位、時間及備註。置頂後可從摘要快速新增。'),
                       ('回顧資料', '開啟指標詳情，切換趨勢時間範圍，查看歷史、編輯或刪除記錄。'),
                       ('備份及遷移', '在摘要設定中開啟匯入與匯出。選擇加密 .healthset 備份並設定密碼，儲存檔案。新裝置選擇檔案匯入，輸入密碼，預覽並確認合併。')],
             'privacy': [('適用範圍', '本聲明適用於陳濤（網遐）開發的健康集（HealthSet，應用識別碼 cc.ct106.healthset）及其官網。'),
                         ('本機資料', '應用程式在本機儲存使用者輸入的指標定義、測量值、單位、時間、備註及顯示偏好。無須註冊帳號，沒有廣告 SDK，不會向開發者伺服器傳送這些健康記錄。'),
                         ('系統健康資料與權限',
                          '可選擇連接 Apple 健康或 Health '
                          'Connect，只讀取你授權且支援的健康資料，例如身體測量、心率、血壓、活動、睡眠及血糖。平台資料僅在裝置記憶體中用於顯示，不寫入健康平台、不複製至 App '
                          '本機資料庫，也不上傳開發者伺服器。可於系統設定撤回授權。目前不提供 iCloud 或跨平台自動同步。Android 停用 App 自動備份；iOS '
                          '系統級備份取決於系統設定。系統檔案選擇器僅存取你選定的檔案。'),
                         ('匯入與匯出',
                          '加密 .healthset 檔案採用 AES-256-GCM，密碼由你保管，開發者無法重設。可匯出或備份手動輸入或匯入的本機記錄；從 Apple 健康或 '
                          'Health Connect 讀取的記錄不包含在檔案中。JSON、CSV 和 Markdown 為明文。若使用雲端硬碟等服務，適用該服務政策。'),
                         ('匿名使用統計',
                          '匿名使用統計預設啟用，可在 App 設定中停用以停止後續統計。自託管 AppStats 僅接收啟動及每日活躍事件與時間、隨機程序工作階段、App '
                          '版本及建置號碼、平台、偵錯標記及協定版本。不包含健康指標、數值、記錄、權限狀態、匯出內容、裝置型號或持續裝置／使用者識別碼。伺服器為估算使用人數，按 App '
                          '與日期對連線 IP 進行匿名雜湊，不保存原始 IP。'),
                         ('管理與刪除',
                          '可在應用程式內編輯、刪除記錄。解除安裝可能移除本機資料；系統備份與手動匯出檔案需另外管理。開發者沒有遠端副本可查詢或刪除。 系統健康記錄須於原平台或來源 App '
                          '管理；健康集僅讀取，不會編輯或刪除原記錄。可於系統設定撤回讀取權限。'),
                         ('官網', '本站不嵌入分析或第三方追蹤程式，不要求輸入健康資料。託管服務可能依其政策處理必要的網路請求資訊。'),
                         ('聯絡及變更', '若有隱私疑問，可透過開發者主頁聯絡。功能或資料處理方式改變時，本聲明將於相應版本上線前更新。')],
             'faq': [('能自動同步嗎？',
                      '授權後可讀取 Apple 健康或 Health Connect 的既有支援記錄，但這並非跨平台同步。手動記錄可透過加密檔案在 iOS 與 Android '
                      '間交換，匯入只合併，不覆蓋既有記錄。'),
                     ('忘記檔案密碼怎麼辦？', '開發者無法找回。請分開保管密碼和備份檔案。'),
                     ('能拿來診斷嗎？', '健康集是個人記錄工具，不提供診斷、治療建議或醫學判斷。'),
                     ('支援哪些語言與系統？', '簡體中文、繁體中文、英語、日語、韓語及德語。支援 iOS 17 及以上、Android 10 及以上。'),
                     ('如何回報問題？', '透過開發者主頁聯絡，附上裝置型號、系統版本及重現步驟，請勿傳送真實健康資料或解密密碼。')],
             'dev': '開發與建置',
             'test': '測試與資料規約',
             'readme': '目前為開發版本，尚未在商店發布。 匿名使用統計預設開啟，可在設定中關閉；不會上傳健康記錄。',
             'contact': '開發者主頁',
             'notice': '僅供個人記錄，不提供醫學診斷或治療建議。',
             'hero_privacy': ('資料只留在裝置上', '無須帳號，不上傳健康記錄；手動輸入的資料可自行匯出加密備份。', '指標摘要', '長期趨勢')},
 'en': {'lang': 'en',
        'label': 'English',
        'name': 'HealthSet',
        'nav': ['Home', 'Guide', 'Privacy', 'Support'],
        'headline': 'Track the health metrics your system app misses.',
        'intro': 'Manually log uric acid, creatinine, liver markers and blood lipids from lab reports. '
                 'Optionally connect Apple Health or Health Connect to review supported existing '
                 'measurements alongside your own records and long-term trends.',
        'status': 'Personal health and lab records',
        'cta': 'See how it works',
        'feature_title': 'Built for lab results and health checkups',
        'features': [('101 built-in metrics',
                      'Find liver, kidney and lipid measurements by name or abbreviation. Create custom '
                      'metrics for values that are hard to record in your system health app.'),
                     ('Connect your health app',
                      'Optionally connect Apple Health on iOS or Health Connect on Android, grant access to '
                      'supported metrics, and see your existing measurements alongside manual records.'),
                     ('History and trends',
                      'Review day, week, month, half-year and year charts. Inspect and edit the original '
                      'records.'),
                     ('Your data stays yours',
                      'No account required. Store records locally, export an encrypted backup and manually '
                      'merge it on another device.')],
        'gallery': 'See the whole picture',
        'gallerynote': 'Example data for illustration.',
        'captions': ['Metric summary', 'Uric acid trends', 'Lab categories', 'Encrypted backup'],
        'guide': [('Connect your health app',
                   'Choose whether to connect when first opening HealthSet. Select the types you allow the '
                   'app to read in the system permission screen; revisit access or refresh in Settings. '
                   'Results depend on your OS, granted permissions and available records.'),
                  ('Choose a lab metric',
                   'Open Browse and search for uric acid, creatinine or ALT. You can also create a custom '
                   'numeric metric and its unit.'),
                  ('Log a reading',
                   'Use the add button to enter a value, unit, measurement time and optional note. Pin it '
                   'for quick access from Summary.'),
                  ('Review your history',
                   'Open the metric details, change the chart range, inspect, edit or delete a reading.'),
                  ('Back up or move devices',
                   'Open Import & Export in Summary settings. Choose an encrypted .healthset backup, set a '
                   'password and save the file. On the new device, select the file, enter the password, '
                   'review the preview and confirm the merge.')],
        'privacy': [('Scope',
                     'This statement covers HealthSet (application identifier cc.ct106.healthset), developed '
                     'by Tao Chen, and its website.'),
                    ('Local data',
                     'The app stores entered metric definitions, measurements, units, timestamps, notes and '
                     'display preferences on your device. No account or advertising SDK is required; these '
                     'health records are not sent to the developer server.'),
                    ('System health data and permissions',
                     'You may connect Apple Health or Health Connect. The app reads only supported health '
                     'data you authorize, including measurements of the body, heart rate, blood pressure, '
                     'activity, sleep and blood glucose. Provider records are displayed in memory on your '
                     'device: they are not written back to the provider, copied into the app database or '
                     'uploaded to a developer server. Revoke access in system settings. No iCloud or '
                     'cross-platform automatic sync is provided. Android app auto-backup is disabled; iOS '
                     'system backups depend on system settings. The system file picker accesses only files '
                     'you select.'),
                    ('Import and export',
                     'Encrypted .healthset files use AES-256-GCM. You keep the password; the developer '
                     'cannot reset it. Only local records entered manually or imported from files can be '
                     'exported or backed up; records read from Apple Health or Health Connect are excluded. '
                     'JSON, CSV and Markdown are unencrypted. External storage services you choose are '
                     'governed by their own policies.'),
                    ('Anonymous usage statistics',
                     'Anonymous usage statistics are enabled by default. You can turn them off in app '
                     'Settings to stop new reports. Self-hosted AppStats receives only launch and daily '
                     'activity events, their timestamps, a random process session, app version and build, '
                     'platform, debug flag and protocol version. It receives no health metrics, values, '
                     'records, permission state, export content, device model or persistent device or user '
                     'identifier. To estimate user counts, the server uses an anonymous per-app, per-day '
                     'hash of the connection IP and does not retain the raw IP.'),
                    ('Access and deletion',
                     'You can edit and delete records in the app. Uninstalling may remove local app data; '
                     'manage system backups and exported files separately. The developer has no remote copy '
                     'to access or erase. Manage system health records in their original provider or source '
                     'app. HealthSet reads them without editing or deleting them; you may revoke read access '
                     'in system settings.'),
                    ('Website',
                     'This site does not contain analytics or third-party tracking scripts and does not '
                     'request health data. Hosting services may process necessary web request information '
                     'under their own policies.'),
                    ('Contact and changes',
                     'For privacy questions, contact the developer through the developer homepage. If data '
                     'handling changes, this statement will be updated before the corresponding release.')],
        'faq': [('Does it sync automatically?',
                 'After granting access, you can read supported existing records from Apple Health or Health '
                 'Connect. This is not cross-platform sync. Manually entered data can be exchanged between '
                 'iOS and Android via encrypted files; imports merge without overwriting existing records.'),
                ('What if I lose the password?',
                 'The developer cannot recover it. Keep your backup file and password separately.'),
                ('Can it diagnose a condition?',
                 'No. HealthSet is a personal recording tool, not a source of medical diagnosis or treatment '
                 'advice.'),
                ('Which languages and platforms are supported?',
                 'Simplified Chinese, Traditional Chinese, English, Japanese, Korean and German. Supports '
                 'iOS 17+ and Android 10+.'),
                ('How do I report a problem?',
                 'Contact the developer through the developer homepage. Include device model, OS version and '
                 'steps to reproduce. Please do not send real health records or backup passwords.')],
        'dev': 'Development and builds',
        'test': 'Testing and data conventions',
        'readme': 'In development; not yet released in app stores. Anonymous usage statistics are on by '
                  'default and can be disabled in Settings; no health records are uploaded.',
        'contact': 'Developer homepage',
        'notice': 'For personal recording only. Not medical diagnosis or treatment advice.',
        'hero_privacy': ('Your health records stay on your device',
                         'No account or upload of health records. Export an encrypted backup of your '
                         'manually entered records yourself.',
                         'Metric summary',
                         'Long-term trends')},
 'ja': {'lang': 'ja',
        'label': '日本語',
        'name': 'HealthSet',
        'nav': ['ホーム', '使い方', 'プライバシー', 'サポート'],
        'headline': '標準の健康アプリで記録しにくい検査項目も。',
        'intro': '尿酸、クレアチニン、肝機能、脂質などの健診・検査値を手動で記録。Apple ヘルスケアまたは Health Connect '
                 'に接続すると、対応する既存記録と合わせて長期的な推移を確認できます。',
        'status': '個人の健康・検査記録',
        'cta': '使い方を見る',
        'feature_title': '健診・血液検査の結果を記録',
        'features': [('101 種類の測定項目', '肝機能、腎機能、脂質などを名称や略語で検索。標準の健康アプリに入力しにくい数値は独自の項目として追加できます。'),
                     ('標準の健康アプリに接続',
                      'iOS の Apple ヘルスケアまたは Android の Health Connect に任意で接続し、許可した対応項目の既存記録を手動の記録と合わせて表示します。'),
                     ('履歴とグラフ', '日・週・月・半年・年のグラフを表示。個別の記録も確認・編集できます。'),
                     ('データは自分の手元に', 'アカウント不要。端末内に記録し、暗号化バックアップを手動で別の端末に統合できます。')],
        'gallery': '変化をひと目で確認',
        'gallerynote': '表示用のサンプルデータです。',
        'captions': ['検査値の概要', '尿酸の推移', '検査項目の分類', '暗号化バックアップ'],
        'guide': [('健康アプリに接続',
                   '初回起動時に接続またはスキップを選択します。システムの許可画面で読み取りを許可する種類を選択し、設定から再確認や更新ができます。表示内容は '
                   'OS、許可、既存データによって異なります。'),
                  ('検査項目を選択', 'ブラウズで尿酸、クレアチニン、ALT などを検索します。独自の数値項目と単位も設定できます。'),
                  ('測定値を追加', '追加ボタンから値、単位、測定日時、メモを入力。概要に固定するとすばやく入力できます。'),
                  ('履歴を振り返る', '指標の詳細画面で期間を変更し、履歴の確認、編集、削除ができます。'),
                  ('バックアップと移行',
                   '概要の設定からインポート・エクスポートを開きます。暗号化 .healthset '
                   'ファイルを選び、パスワードを設定して保存。新しい端末でファイルを選択し、パスワードを入力、内容を確認して統合します。')],
        'privacy': [('対象', '本声明は Tao Chen が開発した HealthSet（アプリ識別子 cc.ct106.healthset）および公式サイトに適用されます。'),
                    ('端末内データ',
                     'アプリは入力された項目の定義、測定値、単位、時刻、メモ、表示設定を端末に保存します。アカウントや広告 SDK は不要で、健康記録を開発者サーバーに送信しません。'),
                    ('健康アプリのデータと権限',
                     'Apple ヘルスケアまたは Health Connect '
                     'に任意で接続できます。身体測定、心拍、血圧、活動、睡眠、血糖など、許可した対応データだけを読み取ります。取得データは端末のメモリ上で表示するだけで、健康アプリへの書き込み、端末内データベースへの複製、開発者サーバーへの送信は行いません。システム設定から権限を取り消せます。iCloud '
                     'や異なるプラットフォーム間の自動同期には未対応です。Android のアプリ自動バックアップは無効、iOS '
                     'のシステムバックアップはシステム設定に従います。ファイル選択では指定したファイルのみ利用します。'),
                    ('入出力',
                     '暗号化 .healthset ファイルは AES-256-GCM '
                     'を使用します。パスワードは自分で管理し、開発者は再設定できません。手動で記録またはファイルから取り込んだ端末内の記録のみバックアップやエクスポートの対象です。Apple '
                     'ヘルスケアや Health Connect から読み取った記録は含まれません。JSON、CSV、Markdown '
                     'は暗号化されません。外部ストレージサービスを利用する場合は、そのポリシーが適用されます。'),
                    ('匿名の利用統計',
                     '匿名の利用統計は初期状態で有効ですが、設定で無効にして新規送信を停止できます。自前で運用する AppStats '
                     'が受け取る情報は起動と日次の利用イベント、時刻、ランダムなプロセスセッション、アプリのバージョン・ビルド番号、プラットフォーム、デバッグフラグ、プロトコルバージョンのみです。健康項目・数値・記録、権限の状態、エクスポート内容、端末機種、永続的な端末・利用者 '
                     'ID は含みません。サーバーは利用者数の推定のため、接続元 IP をアプリと日付ごとに匿名ハッシュ化し、生の IP を保存しません。'),
                    ('管理と削除',
                     '記録はアプリ内で編集・削除できます。アンインストールで端末内データが失われる場合があります。システムバックアップや書き出したファイルは別途管理してください。開発者に遠隔のコピーはありません。 '
                     '健康アプリの記録は元のプラットフォームや提供元アプリで管理します。HealthSet は読み取り専用で編集・削除を行いません。システム設定から権限を取り消せます。'),
                    ('ウェブサイト',
                     '本サイトにはアクセス解析や第三者の追跡スクリプトはなく、健康情報の入力を求めません。ホスティングサービスは各自の方針に従い必要な通信情報を処理することがあります。'),
                    ('お問い合わせと変更', 'プライバシーに関する質問は開発者ホームページからご連絡ください。取り扱いが変わる場合は、該当版の公開前に更新します。')],
        'faq': [('自動同期できますか？',
                 '許可後、Apple ヘルスケアや Health Connect の対応する既存記録を読み取れます。異なるプラットフォーム間の同期ではありません。手動記録は暗号化ファイルで iOS '
                 'と Android 間を移行でき、既存記録を上書きせずに統合します。'),
                ('パスワードを忘れたら？', '開発者は復元できません。ファイルとパスワードは別々に保管してください。'),
                ('診断に使えますか？', '個人の記録用で、診断や治療の助言は提供しません。'),
                ('対応言語と OS は？', '中国語（簡体・繁体）、英語、日本語、韓国語、ドイツ語。iOS 17 以降、Android 10 以降に対応。'),
                ('不具合の報告方法は？', '開発者ホームページから、端末名、OS、再現手順をご連絡ください。実際の健康記録やバックアップのパスワードは送らないでください。')],
        'dev': '開発・ビルド',
        'test': 'テストとデータ仕様',
        'readme': '開発中で、まだアプリストアには公開されていません。 匿名の利用統計は初期状態で有効ですが、設定から無効にできます。健康記録は送信されません。',
        'contact': '開発者ホームページ',
        'notice': '個人記録用です。診断や治療の助言は行いません。',
        'hero_privacy': ('健康記録は端末内に保存', 'アカウント不要。健康記録を送信せず、手動記録の暗号化バックアップを自分で作成できます。', '検査値の概要', '長期的な推移')},
 'ko': {'lang': 'ko',
        'label': '한국어',
        'name': 'HealthSet',
        'nav': ['홈', '사용 안내', '개인정보 처리방침', '지원'],
        'headline': '기본 건강 앱이 놓친 지표까지 기록하세요.',
        'intro': '요산, 크레아티닌, 간 기능, 혈중 지질 등의 검사 결과를 직접 기록하세요. Apple 건강 또는 Health Connect에 연결하여 지원되는 기존 측정값과 '
                 '수동 기록을 함께 보고 장기 추세를 확인할 수 있습니다.',
        'status': '개인 건강 및 검사 기록',
        'cta': '사용 방법 보기',
        'feature_title': '건강검진과 검사 결과를 위한 기록',
        'features': [('101개 기본 지표',
                      '간 기능, 신장 기능, 지질 등 분류를 이름이나 약어로 검색할 수 있습니다. 기본 건강 앱에서 기록하기 어려운 수치도 사용자 지표로 추가하세요.'),
                     ('건강 앱에 연결',
                      'iOS의 Apple 건강 또는 Android의 Health Connect에 선택적으로 연결하고, 허용한 지원 지표를 기존 기록과 함께 확인할 수 '
                      '있습니다.'),
                     ('기록과 추세', '일·주·월·반년·연간 차트를 확인하고 원본 기록을 조회하거나 수정합니다.'),
                     ('내 데이터는 내 손에', '계정 없이 기기에 저장합니다. 암호화 백업을 내보내 다른 기기에서 수동으로 병합할 수 있습니다.')],
        'gallery': '변화를 한눈에',
        'gallerynote': '표시용 예시 데이터입니다.',
        'captions': ['지표 요약', '요산 추이', '검사 지표 분류', '암호화 백업'],
        'guide': [('건강 앱 연결',
                   '첫 실행 시 연결하거나 건너뛸 수 있습니다. 시스템 권한 화면에서 읽기를 허용할 데이터 유형을 선택하고, 설정에서 권한을 다시 확인하거나 새로 고침하세요. '
                   '결과는 OS, 권한 및 보유 기록에 따라 달라집니다.'),
                  ('검사 지표 선택', '둘러보기에서 요산, 크레아티닌, ALT 등을 검색하세요. 사용자 지정 숫자 지표와 단위도 만들 수 있습니다.'),
                  ('측정값 추가', '추가 버튼을 눌러 수치, 단위, 측정 시간 및 메모를 입력합니다. 요약에 고정하면 빠르게 기록할 수 있습니다.'),
                  ('기록 확인', '지표 상세에서 기간을 변경하고 기록을 확인, 수정 또는 삭제할 수 있습니다.'),
                  ('백업 및 기기 변경',
                   '요약 설정에서 가져오기·내보내기를 엽니다. 암호화 .healthset 파일을 선택해 암호를 설정하고 저장합니다. 새 기기에서 파일을 선택하고 암호를 입력한 후 '
                   '미리보기를 확인하여 병합합니다.')],
        'privacy': [('적용 범위', '본 방침은 Tao Chen이 개발한 HealthSet(앱 식별자 cc.ct106.healthset)과 공식 홈페이지에 적용됩니다.'),
                    ('기기 내 데이터',
                     '입력한 지표 정의, 측정값, 단위, 시간, 메모 및 표시 설정을 기기에 저장합니다. 계정이나 광고 SDK 없이 사용하며 건강 기록을 개발자 서버에 전송하지 '
                     '않습니다.'),
                    ('시스템 건강 데이터와 권한',
                     'Apple 건강 또는 Health Connect에 선택적으로 연결합니다. 신체 측정, 심박수, 혈압, 활동, 수면, 혈당 등 사용자가 허용한 지원 데이터만 '
                     '읽습니다. 플랫폼의 기존 기록은 기기 메모리에서 표시하는 데에만 사용하며, 원래 플랫폼에 쓰거나 앱 데이터베이스에 복사하거나 개발자 서버에 업로드하지 '
                     '않습니다. 시스템 설정에서 권한을 철회할 수 있습니다. iCloud 및 플랫폼 간 자동 동기화는 지원하지 않습니다. Android 앱 자동 백업은 '
                     '비활성화되어 있고 iOS 시스템 백업은 시스템 설정을 따릅니다. 시스템 파일 선택기에서는 선택한 파일에만 접근합니다.'),
                    ('가져오기 및 내보내기',
                     '암호화 .healthset 파일은 AES-256-GCM을 사용합니다. 암호는 직접 관리하며 개발자는 재설정할 수 없습니다. 수동 입력 또는 파일 가져오기로 '
                     '만든 로컬 기록만 내보내거나 백업하며 Apple 건강 또는 Health Connect에서 읽은 기록은 제외합니다. JSON, CSV, Markdown은 '
                     '평문입니다. 외부 저장 서비스를 선택하면 해당 정책이 적용됩니다.'),
                    ('익명 사용 통계',
                     '익명 사용 통계는 기본적으로 활성화되어 있습니다. 앱 설정에서 끄면 새로운 통계 전송을 중단할 수 있습니다. 자체 호스팅 AppStats는 앱 실행 및 '
                     '일일 활동 이벤트, 시간, 무작위 프로세스 세션, 앱 버전과 빌드, 플랫폼, 디버그 플래그 및 프로토콜 버전만 받습니다. 건강 지표, 수치, 기록, 권한 '
                     '상태, 내보내기 내용, 기기 모델 또는 지속적인 기기·사용자 식별자는 포함하지 않습니다. 서버는 사용자 수를 추정하기 위해 접속 IP를 앱 및 날짜별로 '
                     '익명 해시 처리하며 원본 IP는 보관하지 않습니다.'),
                    ('관리 및 삭제',
                     '앱 내에서 기록을 수정·삭제할 수 있습니다. 앱 제거 시 기기 내 데이터가 삭제될 수 있습니다. 시스템 백업 및 내보낸 파일은 별도로 관리해야 합니다. '
                     '개발자는 원격 사본을 보유하지 않습니다. 시스템 건강 기록은 원래 플랫폼이나 출처 앱에서 관리합니다. HealthSet은 읽기만 하며 편집 또는 삭제하지 '
                     '않습니다. 시스템 설정에서 권한을 철회할 수 있습니다.'),
                    ('웹사이트',
                     '본 사이트에는 분석이나 제3자 추적 스크립트가 없으며 건강 정보 입력을 요구하지 않습니다. 호스팅 서비스는 자체 정책에 따라 필요한 통신 정보를 처리할 수 '
                     '있습니다.'),
                    ('문의 및 변경', '개인정보 문의는 개발자 홈페이지를 통해 연락해 주세요. 처리 방식이 변경되면 해당 버전이 출시되기 전에 방침을 갱신합니다.')],
        'faq': [('자동 동기화가 되나요?',
                 '권한 허용 후 Apple 건강 또는 Health Connect의 지원되는 기존 기록을 읽을 수 있지만 플랫폼 간 동기화는 아닙니다. 수동 기록은 암호화 파일로 '
                 'iOS와 Android 사이에서 옮길 수 있으며 기존 기록을 덮어쓰지 않습니다.'),
                ('암호를 잊으면 어떻게 하나요?', '개발자가 복구할 수 없습니다. 백업 파일과 암호를 별도로 보관해 주세요.'),
                ('의학적 진단에 사용할 수 있나요?', '개인 기록 도구이며 진단이나 치료에 관한 조언을 제공하지 않습니다.'),
                ('지원 언어와 OS는?', '중국어 간체·번체, 영어, 일본어, 한국어, 독일어. iOS 17+, Android 10+를 지원합니다.'),
                ('문제는 어떻게 신고하나요?', '개발자 홈페이지를 통해 기기 모델, OS 버전 및 재현 절차를 알려 주세요. 실제 건강 기록이나 암호는 보내지 마세요.')],
        'dev': '개발 및 빌드',
        'test': '테스트 및 데이터 규약',
        'readme': '개발 버전이며 아직 앱 스토어에 출시되지 않았습니다. 익명 사용 통계는 기본적으로 켜져 있으며 설정에서 끌 수 있습니다. 건강 기록은 업로드하지 않습니다.',
        'contact': '개발자 홈페이지',
        'notice': '개인 기록용입니다. 의학적 진단이나 치료 조언을 제공하지 않습니다.',
        'hero_privacy': ('건강 기록은 기기에만 보관',
                         '계정이나 건강 기록 업로드 없이 사용하며 수동 기록의 암호화 백업을 직접 내보낼 수 있습니다.',
                         '지표 요약',
                         '장기 추이')},
 'de': {'lang': 'de',
        'label': 'Deutsch',
        'name': 'HealthSet',
        'nav': ['Start', 'Anleitung', 'Datenschutz', 'Support'],
        'headline': 'Ergänze die Werte, die deiner Gesundheits-App fehlen.',
        'intro': 'Erfasse Harnsäure, Kreatinin, Leberwerte und Blutfette aus Laborbefunden manuell. Verbinde '
                 'auf Wunsch Apple Health oder Health Connect, um unterstützte vorhandene Messungen zusammen '
                 'mit deinen eigenen Einträgen und Langzeittrends anzusehen.',
        'status': 'Persönliche Gesundheits- und Laborwerte',
        'cta': 'So funktioniert es',
        'feature_title': 'Für Laborwerte und Vorsorgebefunde',
        'features': [('101 vordefinierte Messgrößen',
                      'Finde Leber-, Nieren- und Lipidwerte nach Name oder Abkürzung. Lege eigene Messgrößen '
                      'an, wenn sich Werte in deiner System-App nur schwer erfassen lassen.'),
                     ('Gesundheits-App verbinden',
                      'Verbinde optional Apple Health auf iOS oder Health Connect auf Android. Nach deiner '
                      'Freigabe siehst du unterstützte vorhandene Messungen zusammen mit deinen manuellen '
                      'Einträgen.'),
                     ('Verlauf und Trends',
                      'Zeige Tages-, Wochen-, Monats-, Halbjahres- und Jahresdiagramme an. Einzelne '
                      'Messungen lassen sich prüfen und bearbeiten.'),
                     ('Deine Daten bleiben bei dir',
                      'Kein Konto erforderlich. Daten lokal speichern, verschlüsselte Sicherungen '
                      'exportieren und auf einem anderen Gerät manuell zusammenführen.')],
        'gallery': 'Veränderungen auf einen Blick',
        'gallerynote': 'Beispieldaten zur Veranschaulichung.',
        'captions': ['Messwertübersicht',
                     'Harnsäureverlauf',
                     'Laborwertkategorien',
                     'Verschlüsselte Sicherung'],
        'guide': [('Gesundheits-App verbinden',
                   'Wähle beim ersten Start, ob du eine Verbindung herstellen möchtest. Wähle im '
                   'Systemdialog die freigegebenen Datentypen aus; in den Einstellungen kannst du die '
                   'Freigabe prüfen oder Daten aktualisieren. Die Anzeige hängt vom Betriebssystem, den '
                   'Berechtigungen und vorhandenen Daten ab.'),
                  ('Laborwert auswählen',
                   'Öffne die Messgrößenübersicht und suche nach Harnsäure, Kreatinin oder ALT. Du kannst '
                   'auch eine eigene numerische Messgröße mit Einheit anlegen.'),
                  ('Messung eintragen',
                   'Über die Schaltfläche zum Hinzufügen Wert, Einheit, Messzeit und Notiz erfassen. Häufig '
                   'genutzte Werte anheften.'),
                  ('Verlauf ansehen',
                   'Öffne die Messgrößendetails, ändere den Diagrammzeitraum und prüfe, bearbeite oder '
                   'lösche Einträge.'),
                  ('Sichern und Gerät wechseln',
                   'Öffne Import & Export in den Übersichtseinstellungen. Wähle eine verschlüsselte '
                   '.healthset-Sicherung, vergib ein Passwort und speichere die Datei. Auf dem neuen Gerät '
                   'Datei auswählen, Passwort eingeben, Vorschau prüfen und Zusammenführung bestätigen.')],
        'privacy': [('Geltungsbereich',
                     'Diese Erklärung gilt für HealthSet (App-ID cc.ct106.healthset) von Tao Chen und seine '
                     'Website.'),
                    ('Lokale Daten',
                     'Die App speichert eingegebene Messgrößen, Messwerte, Einheiten, Zeitpunkte, Notizen '
                     'und Anzeigeeinstellungen auf dem Gerät. Es sind weder Konto noch Werbe-SDK nötig; '
                     'Gesundheitsdaten werden nicht an den Entwickler-Server gesendet.'),
                    ('System-Gesundheitsdaten und Berechtigungen',
                     'Apple Health oder Health Connect kann optional verbunden werden. Die App liest '
                     'ausschließlich freigegebene unterstützte Daten, beispielsweise Körpermesswerte, '
                     'Herzfrequenz, Blutdruck, Aktivität, Schlaf und Blutzucker. Diese Daten werden nur im '
                     'Gerätespeicher angezeigt, nicht in den Anbieter zurückgeschrieben, in die '
                     'App-Datenbank kopiert oder an Entwickler-Server gesendet. Du kannst die Freigabe in '
                     'den Systemeinstellungen widerrufen. Es gibt keine iCloud- oder plattformübergreifende '
                     'automatische Synchronisierung. Die automatische Android-App-Sicherung ist deaktiviert, '
                     'iOS-Systemsicherungen hängen von den Systemeinstellungen ab. Die Dateiauswahl greift '
                     'nur auf ausgewählte Dateien zu.'),
                    ('Import und Export',
                     'Verschlüsselte .healthset-Dateien verwenden AES-256-GCM. Du verwaltest das Passwort '
                     'selbst; der Entwickler kann es nicht zurücksetzen. Nur manuell erfasste oder aus '
                     'Dateien importierte lokale Einträge sind in Exporten und Sicherungen enthalten; aus '
                     'Apple Health oder Health Connect gelesene Daten sind ausgeschlossen. JSON, CSV und '
                     'Markdown bleiben unverschlüsselt. Für gewählte externe Speicherdienste gelten deren '
                     'Richtlinien.'),
                    ('Anonyme Nutzungsstatistik',
                     'Anonyme Nutzungsstatistik ist standardmäßig aktiviert und kann in den '
                     'App-Einstellungen deaktiviert werden, um neue Meldungen zu unterbinden. Das selbst '
                     'gehostete AppStats erhält nur Start- und tägliche Aktivitätsereignisse, Zeitstempel, '
                     'eine zufällige Prozess-Sitzung, App-Version und Build, Plattform, Debug-Flag und '
                     'Protokollversion. Es erhält keine Gesundheitsmessgrößen, Werte, Datensätze, '
                     'Berechtigungszustände, Exportinhalte, Gerätemodelle oder dauerhafte Geräte- oder '
                     'Nutzerkennung. Zur Schätzung der Nutzerzahl bildet der Server einen anonymen Hash der '
                     'Verbindungs-IP pro App und Tag; die ursprüngliche IP wird nicht gespeichert.'),
                    ('Zugriff und Löschung',
                     'Einträge können in der App bearbeitet und gelöscht werden. Eine Deinstallation kann '
                     'lokale Daten entfernen. Systemsicherungen und exportierte Dateien müssen separat '
                     'verwaltet werden. Der Entwickler besitzt keine entfernte Kopie. '
                     'System-Gesundheitsdaten verwaltest du in der ursprünglichen Plattform oder Quell-App. '
                     'HealthSet liest sie nur und ändert oder löscht sie nicht. In den Systemeinstellungen '
                     'kannst du den Zugriff widerrufen.'),
                    ('Website',
                     'Diese Website enthält keine Analyse- oder Tracking-Skripte Dritter und fragt keine '
                     'Gesundheitsdaten ab. Hostingdienste können notwendige Netzwerk-Anfragedaten nach '
                     'eigenen Richtlinien verarbeiten.'),
                    ('Kontakt und Änderungen',
                     'Bei Fragen zum Datenschutz kontaktiere den Entwickler über dessen Homepage. Bei '
                     'Änderungen der Datenverarbeitung wird diese Erklärung vor Veröffentlichung der '
                     'entsprechenden Version aktualisiert.')],
        'faq': [('Synchronisiert die App automatisch?',
                 'Nach Freigabe können unterstützte vorhandene Daten aus Apple Health oder Health Connect '
                 'gelesen werden. Das ist keine plattformübergreifende Synchronisierung. Manuelle Einträge '
                 'lassen sich per verschlüsselter Datei zwischen iOS und Android übertragen; vorhandene '
                 'Einträge werden beim Import nicht überschrieben.'),
                ('Was, wenn ich das Passwort verliere?',
                 'Der Entwickler kann es nicht wiederherstellen. Bewahre Datei und Passwort getrennt auf.'),
                ('Kann die App Diagnosen stellen?',
                 'Nein. HealthSet ist ein persönliches Aufzeichnungswerkzeug und bietet keine Diagnose oder '
                 'Behandlungsempfehlung.'),
                ('Welche Sprachen und Systeme werden unterstützt?',
                 'Vereinfachtes und traditionelles Chinesisch, Englisch, Japanisch, Koreanisch und Deutsch. '
                 'Unterstützt iOS 17+ und Android 10+.'),
                ('Wie melde ich ein Problem?',
                 'Kontaktiere den Entwickler über seine Homepage und nenne Gerätemodell, OS-Version und '
                 'Schritte zur Reproduktion. Sende keine echten Gesundheitsdaten oder Passwörter.')],
        'dev': 'Entwicklung und Build',
        'test': 'Tests und Datenkonventionen',
        'readme': 'In Entwicklung; noch nicht in App-Stores veröffentlicht. Anonyme Nutzungsstatistik ist '
                  'standardmäßig aktiv und in den Einstellungen abschaltbar; Gesundheitsdaten werden nicht '
                  'hochgeladen.',
        'contact': 'Entwickler-Homepage',
        'notice': 'Nur zur persönlichen Aufzeichnung; keine Diagnose oder Behandlungsempfehlung.',
        'hero_privacy': ('Deine Gesundheitsdaten bleiben auf dem Gerät',
                         'Kein Konto und kein Upload von Gesundheitsdaten. Eine verschlüsselte Sicherung '
                         'deiner manuellen Einträge kannst du selbst exportieren.',
                         'Messwertübersicht',
                         'Langzeitverlauf')}}

# Keep the advertised catalogue count aligned with the same bundled native catalogue.
from pathlib import Path
import json
_CATALOG=json.loads((Path(__file__).resolve().parents[1]/'shared/metrics/v1.json').read_text())
# Websites are deployable separately from the native source; use the verified public-copy count
# if an older source checkout predates the supplemental metadata.
_SUPPLEMENT_COUNT=sum(x.get('supplemental') is True for x in _CATALOG) if all('supplemental' in x for x in _CATALOG) else 74
_LOCK={
 'zh-Hans':('可在设置中启用应用锁，防止他人直接查看记录。','应用锁','在设置中打开应用锁，使用系统验证解锁。默认关闭，冷启动及退出到后台后重新进入应用时会锁定。','应用访问保护','应用锁为可选本地访问保护，默认关闭。启用及停用时由操作系统进行身份验证；应用不获取、不保存、不上传密码或生物识别信息。锁定时遮挡应用预览；Android 启用后还会禁止截图。此功能并非数据库加密，不随备份恢复。'),
 'zh-Hant':('可在設定中啟用 App 鎖定，防止他人直接查看記錄。','App 鎖定','在設定中啟用 App 鎖定，使用系統驗證解鎖。預設關閉，冷啟動與進入背景後重新開啟 App 時會鎖定。','App 存取保護','App 鎖定為可選的本機存取保護，預設關閉。啟用及停用時由作業系統進行身分驗證；App 不取得、不儲存、不上傳密碼或生物辨識資訊。鎖定時遮蔽 App 預覽；Android 啟用後亦會禁止截圖。此功能並非資料庫加密，不會隨備份還原。'),
 'en':('Enable App Lock in Settings to protect access to your records.','App Lock','Enable App Lock in Settings and unlock through system authentication. It is off by default and locks on cold launch and when returning from the background.','App access protection','App Lock is optional local access protection, off by default. The operating system handles authentication when enabling or disabling it; HealthSet does not obtain, store or upload passwords or biometric details. App previews are obscured while protected; Android also prevents screenshots when enabled. App Lock is not database encryption and is not restored from backups.'),
 'ja':('設定のアプリロックを有効にして、記録を他人に見られないようにできます。','アプリロック','設定でアプリロックを有効にし、システム認証でロックを解除できます。初期状態では無効で、起動時やバックグラウンドから戻る際にロックします。','アプリへのアクセス保護','アプリロックは任意の端末内アクセス保護機能で、初期状態では無効です。有効化・無効化の認証はOSが処理し、HealthSetがパスワードや生体認証情報を取得・保存・送信することはありません。保護中はアプリのプレビューが隠れ、Androidではスクリーンショットも禁止されます。データベースの暗号化ではなく、バックアップから復元されません。'),
 'ko':('설정에서 앱 잠금을 켜 기록에 대한 접근을 보호할 수 있습니다.','앱 잠금','설정에서 앱 잠금을 켜고 시스템 인증으로 잠금을 해제하세요. 기본적으로 꺼져 있으며 앱을 새로 실행하거나 백그라운드에서 돌아올 때 잠깁니다.','앱 접근 보호','앱 잠금은 선택 가능한 기기 내 접근 보호 기능으로 기본적으로 꺼져 있습니다. 활성화 또는 비활성화 시 운영체제가 인증을 처리하며 HealthSet은 암호나 생체 인증 정보를 취득, 저장, 전송하지 않습니다. 보호 중 앱 미리보기가 가려지며 Android에서는 스크린샷도 차단됩니다. 데이터베이스 암호화 기능이 아니며 백업에서 복원되지 않습니다.'),
 'de':('Aktiviere die App-Sperre in den Einstellungen, um den Zugriff auf deine Einträge zu schützen.','App-Sperre','Aktiviere die App-Sperre in den Einstellungen und entsperre sie per Systemauthentifizierung. Sie ist standardmäßig aus und sperrt die App beim Kaltstart sowie bei der Rückkehr aus dem Hintergrund.','Zugriffsschutz der App','Die App-Sperre ist ein optionaler lokaler Zugriffsschutz und standardmäßig deaktiviert. Das Betriebssystem übernimmt die Authentifizierung beim Aktivieren oder Deaktivieren; HealthSet erfasst, speichert und übermittelt weder Passwörter noch biometrische Daten. Bei aktivem Schutz wird die App-Vorschau verdeckt; Android verhindert zusätzlich Screenshots. Die Funktion verschlüsselt die Datenbank nicht und wird nicht aus Sicherungen wiederhergestellt.')
}
for _locale,_content in L.items():
    _sentence,_guide_title,_guide_body,_privacy_title,_privacy_body=_LOCK[_locale]
    _title,_description=_content['features'][-1]
    _content['features'][-1]=(_title,_description+' '+_sentence)
    _content['guide'].insert(-1,(_guide_title,_guide_body))
    _content['privacy'].insert(2,(_privacy_title,_privacy_body))

# Health Connect limits historical access; the app never promises unavailable records.
_HISTORY={
 'zh-Hans':('搜索化验指标','Health Connect 可展示最多近一年可读取的数据。支持历史权限的设备可额外授权；未授权时受系统历史访问范围限制。'),
 'zh-Hant':('搜尋化驗指標','Health Connect 可顯示最多近一年可讀取的資料。支援歷史權限的裝置可額外授權；未授權時受系統歷史存取範圍限制。'),
 'en':('Search lab metrics','Health Connect shows up to a year of readable data. Grant history access separately where supported; without it, the system limits accessible historical records.'),
 'ja':('検査項目の検索','Health Connect では読み取り可能な最大1年分のデータが表示されます。対応端末では履歴へのアクセス権限を別途付与でき、許可しない場合はシステムによって過去の記録へのアクセスが制限されます。'),
 'ko':('검사 지표 검색','Health Connect에서 읽을 수 있는 최대 1년간의 데이터가 표시됩니다. 지원 기기에서는 기록 접근 권한을 별도로 허용할 수 있으며 허용하지 않으면 시스템이 과거 기록 접근 범위를 제한합니다.'),
 'de':('Laborwerte suchen','Health Connect zeigt bis zu einem Jahr lesbarer Daten. Auf unterstützten Geräten kann der Verlauf separat freigegeben werden; ohne diese Berechtigung beschränkt das System den Zugriff auf ältere Einträge.')
}
for _locale,_content in L.items():
    _caption,_history_note=_HISTORY[_locale]
    _content['captions'][2]=_caption
    _title,_description=_content['guide'][0]
    _content['guide'][0]=(_title,_description+' '+_history_note)

# System health visibility is an explicit local preference, separate from OS authorization.
_MODE = {
 'zh-Hans':('系统健康数据显示默认关闭。','首次打开时，健康集会询问是否显示系统健康数据。开启后可选择连接 Apple 健康（iOS）或 Health Connect（Android），并在系统授权界面选择允许读取的数据。若选择以后再说或在设置关闭，只显示补充和自定义指标，不再查询系统健康数据或显示连接提示。可随时在设置中开启。关闭不会删除已有记录或撤销系统权限。','系统健康数据显示默认关闭；仅在主动开启后才访问系统健康平台，并且只读取已授权的数据。关闭后停止读取并隐藏系统指标，不删除已有本地记录，也不撤销系统授权。'),
 'zh-Hant':('系統健康資料顯示預設關閉。','首次開啟時，健康集會詢問是否顯示系統健康資料。啟用後可選擇連接 Apple 健康（iOS）或 Health Connect（Android），並於系統授權畫面選擇允許讀取的資料。若選擇稍後再說或在設定關閉，僅顯示補充及自訂指標，不再查詢系統健康資料或顯示連接提示。可隨時在設定啟用。關閉不會刪除既有記錄或撤回系統授權。','系統健康資料顯示預設關閉；須主動啟用才會存取系統健康平台，且僅讀取已授權的資料。關閉後停止讀取並隱藏系統指標，不刪除既有本機記錄，也不撤回系統授權。'),
 'en':('System health data is off by default.','On first launch, HealthSet asks whether you would like to show system health data. Enable it to connect Apple Health on iOS or Health Connect on Android and select the data you allow the app to read in the system permission screen. If you choose Later or turn it off in Settings, only additional and custom metrics are shown, without querying the health platform or prompting you to connect. You can enable it later in Settings. Turning it off does not delete existing records or revoke system permissions.','Showing system health data is off by default. HealthSet accesses the health platform only after you choose to enable it, and reads only authorized data. Turning it off stops reading and hides system metrics without deleting local records or revoking system permissions.'),
 'ja':('システムの健康データは初期状態で非表示です。','初回起動時に、システムの健康データを表示するか確認します。有効にすると、iOSのApple ヘルスケアまたはAndroidのHealth Connectに接続し、システムの許可画面で読み取りを許可するデータを選択できます。「後で」または設定で無効にすると、補足項目とカスタム項目のみを表示し、健康プラットフォームへの問い合わせや接続の案内は行いません。設定からいつでも有効にできます。無効にしても既存記録の削除やシステムのアクセス権限の取り消しは行いません。','システムの健康データ表示は初期状態で無効です。ユーザーが有効にした場合のみ健康プラットフォームにアクセスし、許可されたデータのみを読み取ります。無効にすると読み取りを停止し、システムの健康項目を非表示にします。端末内の既存記録やシステムのアクセス権限は保持されます。'),
 'ko':('시스템 건강 데이터 표시는 기본적으로 꺼져 있습니다.','처음 실행하면 시스템 건강 데이터를 표시할지 묻습니다. 켜면 iOS의 Apple 건강 또는 Android의 Health Connect에 연결하고 시스템 권한 화면에서 읽기를 허용할 데이터를 선택할 수 있습니다. 나중에를 선택하거나 설정에서 끄면 보충 및 사용자 지정 지표만 표시하며 건강 플랫폼을 조회하거나 연결을 안내하지 않습니다. 설정에서 언제든지 다시 켤 수 있습니다. 끄더라도 기존 기록을 삭제하거나 시스템 권한을 취소하지 않습니다.','시스템 건강 데이터 표시는 기본적으로 꺼져 있습니다. 사용자가 켠 경우에만 건강 플랫폼에 접근하여 허용된 데이터를 읽습니다. 끄면 읽기를 중단하고 시스템 지표를 숨기지만 기존 기기 내 기록이나 시스템 권한은 유지됩니다.'),
 'de':('System-Gesundheitsdaten sind standardmäßig ausgeblendet.','Beim ersten Start fragt HealthSet, ob System-Gesundheitsdaten angezeigt werden sollen. Aktiviere die Anzeige, um auf iOS Apple Health oder auf Android Health Connect zu verbinden und im Systemdialog die freigegebenen Datentypen auszuwählen. Wenn du „Später“ wählst oder die Anzeige in den Einstellungen ausschaltest, erscheinen nur ergänzende und eigene Messgrößen, ohne Abfragen der Gesundheitsplattform oder Hinweise zur Verbindung. Die Anzeige lässt sich jederzeit in den Einstellungen aktivieren. Das Ausschalten löscht keine vorhandenen Einträge und widerruft keine Systemberechtigungen.','Die Anzeige von System-Gesundheitsdaten ist standardmäßig deaktiviert. HealthSet greift erst nach deiner Aktivierung auf die Gesundheitsplattform zu und liest ausschließlich freigegebene Daten. Beim Ausschalten werden keine weiteren Daten gelesen und System-Messgrößen ausgeblendet; vorhandene lokale Einträge und Systemberechtigungen bleiben erhalten.')
}

for _locale,_content in L.items():
    _feature,_guide,_privacy=_MODE[_locale]
    _title,_description=_content['features'][1]
    _content['features'][1]=(_title,_feature+' '+_description)
    _title,_description=_content['guide'][0]
    _content['guide'][0]=(_title,_guide+' '+_HISTORY[_locale][1])
    # Locate the system-health policy by its position after app access protection.
    _title,_description=_content['privacy'][3]
    _content['privacy'][3]=(_title,_privacy+' '+_description)

# Product copy distinguishes the additional lab catalog from platform-specific system metrics.
_SUPPLEMENT = {
'zh-Hans':('{count} 项补充化验指标','涵盖血常规、肝肾功能、血脂、炎症等 12 类化验指标，可按名称或缩写搜索。开启系统健康数据后还能查看本平台支持的指标；也可创建自定义指标。'),
'zh-Hant':('{count} 項補充化驗指標','涵蓋血常規、肝腎功能、血脂、炎症等 12 類化驗指標，可按名稱或縮寫搜尋。啟用系統健康資料後還能檢視本平台支援的指標，也可建立自訂指標。'),
'en':('{count} additional lab metrics','Browse 12 categories, including blood counts, liver and kidney function, lipids and inflammation. Search names or abbreviations, add custom metrics and enable system health to view the supported metrics on your platform.'),
'ja':('{count} 種類の補足検査項目','血算、肝機能、腎機能、脂質、炎症など12の分類から、名称や略語で検査項目を検索できます。独自の項目を追加でき、システムの健康データを有効にすれば対応する項目も表示できます。'),
'ko':('{count}개 보충 검사 지표','혈구 검사, 간·신장 기능, 지질, 염증 등 12개 분류에서 이름이나 약어로 검색할 수 있습니다. 사용자 지정 지표도 추가할 수 있으며 시스템 건강 데이터를 켜면 해당 플랫폼에서 지원되는 지표도 볼 수 있습니다.'),
'de':('{count} ergänzende Laborwerte','Durchsuche 12 Kategorien wie Blutbild, Leber- und Nierenwerte, Blutfette und Entzündung nach Namen oder Abkürzungen. Lege eigene Messgrößen an und aktiviere System-Gesundheitsdaten, um unterstützte Werte auf deiner Plattform anzuzeigen.'),
}

for _locale,_content in L.items():
    _title,_description=_SUPPLEMENT[_locale]
    _content['features'][0]=(_title.format(count=_SUPPLEMENT_COUNT),_description)

# Verified quick-record entry points, not the independent list-editor workflow.
_QUICK_RECORD={'zh-Hans': '在指标详情的选项中，将常录指标添加到「快速记录」。在摘要中点对应的快速记录卡片，即可填写数值、单位、时间和备注。置顶指标用于查看最新值和趋势。', 'zh-Hant': '在指標詳情的選項中，將常用記錄項目加入「快速記錄」。在摘要中點擊對應卡片，即可輸入數值、單位、時間及備註。置頂指標可檢視最新值及趨勢。', 'en': 'In metric details, add a frequently logged metric to Quick Record from its options. Tap the corresponding Quick Record card in Summary to enter a value, unit, time and optional note. Pinned metrics show the latest value and trend.', 'ja': '項目の詳細画面のオプションから、よく記録する項目をクイック記録に追加します。概要のクイック記録カードをタップして値・単位・測定時刻・メモを入力します。ピン留めした項目は最新値や推移を確認できます。', 'ko': '지표 상세 화면의 옵션에서 자주 기록할 지표를 빠른 기록에 추가합니다. 요약에서 해당 빠른 기록 카드를 눌러 수치, 단위, 시간 및 메모를 입력합니다. 고정 지표에서는 최신값과 추세를 확인할 수 있습니다.', 'de': 'Füge in den Optionen der Messgrößendetails häufig erfasste Messgrößen zur Schnellerfassung hinzu. Tippe auf die entsprechende Karte in der Übersicht und erfasse Wert, Einheit, Zeitpunkt und eine optionale Notiz. Angeheftete Messgrößen zeigen den neuesten Wert und Verlauf.'}
for _locale,_content in L.items():
    _content["guide"][2]=(_content["guide"][2][0],_QUICK_RECORD[_locale])
