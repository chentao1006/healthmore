# -*- coding: utf-8 -*-
# Six localized site and README strings based on implemented features.
L = {'zh-Hans': {'lang': 'zh-Hans',
             'label': '简体中文',
             'name': '健康益',
             'nav': ['首页', '使用指南', '隐私声明', '帮助与支持'],
             'headline': '补全系统健康没有记录的指标。',
             'intro': '尿酸、肌酐、肝功能、血脂……手动补充系统健康中缺少或不便录入的体检与化验数值，也可连接 Apple 健康或 Health Connect，集中查看已有记录和长期趋势。',
             'status': '个人健康化验记录',
             'cta': '了解如何使用',
             'feature_title': '为体检与化验报告而设计',
             'features': [('101 个预置指标', '涵盖肝肾功能、血脂等分类，按名称或缩写搜索。系统健康里不方便记录的数值，也可以创建自定义指标。'),
                          ('连接系统健康',
                           '可选择连接 Apple 健康（iOS / iPadOS）或 Health Connect（Android），经授权读取支持的指标，将已有记录与手动记录一同查看。'),
                          ('历史与趋势', '用日、周、月、半年和年视图回看趋势，查看或编辑每条原始记录。'),
                          ('数据由你掌控', '无需账号，数据留在设备上。可手动导出加密备份并在另一设备合并导入。 应用可完全离线使用，不发送使用统计。')],
             'gallery': '看见每一次变化',
             'gallerynote': '示例数据，仅供展示。',
             'captions': ['指标摘要', '尿酸趋势', '化验指标分类', '加密备份'],
             'guide': [('连接系统健康',
                        '首次打开可选择连接或跳过。在系统授权界面选择允许读取的数据类型，也可在设置中重新授权或刷新。只读取受支持且已授权的数据，系统版本、授权和已有数据会影响显示结果。'),
                       ('选择指标', '在「浏览」中搜索尿酸、肌酐、ALT 等化验项目，或创建自己的数值指标并指定单位。'),
                       ('添加记录', '点击指标的添加按钮，填写数值、单位、时间和备注。置顶后可从摘要快速添加。'),
                       ('回看数据', '打开指标详情，切换趋势时间范围，查看历史、编辑或删除记录。'),
                       ('备份和迁移',
                        '在摘要的设置中打开导入与导出。选择加密 .healthmore 备份并设置密码；把文件存放到可访问的位置。新设备选择文件导入，输入密码，预览并确认合并。')],
             'privacy': [('范围', '本声明适用于陈涛（网遐）开发的健康益（HealthMore，应用标识 com.ct106.healthmore）及其官网。'),
                         ('本地数据', '应用在本机保存用户输入的指标定义、测量值、单位、时间、备注及显示偏好。不要求注册账号；无广告 SDK，不向开发者服务器发送这些健康记录。'),
                         ('系统健康数据和权限',
                          '可选连接 Apple 健康或 Health '
                          'Connect，只读取你授权的受支持健康数据，例如身体测量、心率、血压、活动、睡眠和血糖。平台数据仅在设备内存中用于展示，不写入健康平台，不复制进应用本地数据库，不上传开发者服务器。可在系统设置中撤销授权。当前无 '
                          'iCloud 或跨平台自动同步。Android 禁用应用自动备份；iOS 系统级备份取决于系统设置。系统文件选择器仅访问你选择的文件。'),
                         ('导入与导出',
                          '加密 .healthmore 文件使用 AES-256-GCM，密码由你保管且无法由开发者重置。本地记录（手动录入或导入）可导出或备份；由 Apple 健康或 '
                          'Health Connect 读取的记录不纳入文件。JSON、CSV 和 Markdown '
                          '为明文，请谨慎存储或分享。若自行选择云盘等服务存放文件，其处理受该服务政策约束。'),
                         ('离线与网络', '当前版本的健康益不发起网络请求，不收集使用统计，也不向服务器发送健康记录或设备标识。数据处理在本机完成，不需要账号或服务器。经授权，系统健康数据仍可在本机只读访问；系统备份和用户所选文件存储服务由相应系统或服务独立管理。'),
                         ('管理和删除',
                          '你可在应用中编辑、删除记录。卸载可能移除设备本地应用数据；系统备份与手动导出的文件需另行管理。开发者无远程副本可查询或删除。 '
                          '系统健康记录需在原平台或来源应用管理；健康益仅读取，不会编辑或删除原记录。可通过系统设置撤销读取权限。'),
                         ('官网', '本站不嵌入分析或第三方追踪脚本，不要求输入健康资料。托管服务可能按其政策处理必要的网络请求信息。'),
                         ('联系与变更', '如有隐私疑问，可通过开发者主页联系。功能或处理方式改变时，本声明将在对应版本上线前更新。')],
             'faq': [('可以自动同步吗？',
                      '可在授权后读取 Apple 健康或 Health Connect 已有且受支持的记录；读取并非跨平台同步。手动记录可通过加密文件在 iOS 和 Android '
                      '之间交换，导入仅合并、不覆盖已有记录。'),
                     ('文件密码丢失怎么办？', '无法通过开发者找回。请单独保管密码与备份文件。'),
                     ('能用于诊断吗？', '健康益是个人记录工具，不提供诊断、治疗建议或医学判断。'),
                     ('支持哪些语言和系统？', '简体中文、繁体中文、英语、日语、韩语和德语。支持 iOS / iPadOS 17 及以上、Android 10 及以上。iPad 提供原生自适应横竖屏界面，Apple 健康数据取决于系统版本、授权及该设备上的记录。'),
                     ('如何反馈问题？', '通过开发者主页联系，并说明设备型号、系统版本、问题步骤。请勿发送真实健康数据或解密密码。')],
             'dev': '开发与构建',
             'test': '测试与数据约定',
             'readme': '1.0 首发版本准备发布，商店公开状态以实际审核结果为准。应用可离线使用，不发起网络请求，不收集使用统计或上传健康记录。',
             'contact': '开发者主页',
             'notice': '仅用于个人记录，不提供医学诊断或治疗建议。',
             'hero_privacy': ('数据只留在设备上', '无需账号，不上传健康记录；手动录入的数据可自行导出加密备份。', '指标摘要', '长期趋势')},
 'zh-Hant': {'lang': 'zh-Hant',
             'label': '繁體中文',
             'name': '健康益',
             'nav': ['首頁', '使用指南', '隱私聲明', '幫助與支援'],
             'headline': '補全系統健康未記錄的指標。',
             'intro': '尿酸、肌酐、肝功能、血脂……手動補足系統健康中缺少或不易輸入的健檢與化驗數值，也可連接 Apple 健康或 Health Connect，集中檢視既有紀錄與長期趨勢。',
             'status': '個人健康化驗記錄',
             'cta': '了解如何使用',
             'feature_title': '為健檢與化驗報告而設計',
             'features': [('101 個預設指標', '涵蓋肝腎功能、血脂等分類，按名稱或縮寫搜尋，也可建立自訂指標，補足系統健康不便記錄的數值。'),
                          ('連接系統健康',
                           '可選擇連接 Apple 健康（iOS / iPadOS）或 Health Connect（Android），經授權讀取支援的指標，將既有記錄與手動記錄一同檢視。'),
                          ('歷史與趨勢', '透過日、週、月、半年及年檢視趨勢，查看或編輯每筆原始記錄。'),
                          ('資料由你掌控', '無須帳號，資料留在裝置上。可手動匯出加密備份，並在另一裝置合併匯入。 App 可完全離線使用，不傳送使用統計。')],
             'gallery': '看見每一次變化',
             'gallerynote': '示例資料，僅供展示。',
             'captions': ['指標摘要', '尿酸趨勢', '化驗指標分類', '加密備份'],
             'guide': [('連接系統健康', '首次開啟時可選擇連接或略過。於系統授權畫面選擇允許讀取的資料類型，也可在設定中重新授權或更新。系統版本、授權和既有資料會影響顯示結果。'),
                       ('選擇指標', '在「瀏覽」中搜尋尿酸、肌酐、ALT 等化驗項目，或建立自訂數值指標並指定單位。'),
                       ('新增記錄', '點擊指標的新增按鈕，填寫數值、單位、時間及備註。置頂後可從摘要快速新增。'),
                       ('回顧資料', '開啟指標詳情，切換趨勢時間範圍，查看歷史、編輯或刪除記錄。'),
                       ('備份及遷移', '在摘要設定中開啟匯入與匯出。選擇加密 .healthmore 備份並設定密碼，儲存檔案。新裝置選擇檔案匯入，輸入密碼，預覽並確認合併。')],
             'privacy': [('適用範圍', '本聲明適用於陳濤（網遐）開發的健康益（HealthMore，應用識別碼 com.ct106.healthmore）及其官網。'),
                         ('本機資料', '應用程式在本機儲存使用者輸入的指標定義、測量值、單位、時間、備註及顯示偏好。無須註冊帳號，沒有廣告 SDK，不會向開發者伺服器傳送這些健康記錄。'),
                         ('系統健康資料與權限',
                          '可選擇連接 Apple 健康或 Health '
                          'Connect，只讀取你授權且支援的健康資料，例如身體測量、心率、血壓、活動、睡眠及血糖。平台資料僅在裝置記憶體中用於顯示，不寫入健康平台、不複製至 App '
                          '本機資料庫，也不上傳開發者伺服器。可於系統設定撤回授權。目前不提供 iCloud 或跨平台自動同步。Android 停用 App 自動備份；iOS '
                          '系統級備份取決於系統設定。系統檔案選擇器僅存取你選定的檔案。'),
                         ('匯入與匯出',
                          '加密 .healthmore 檔案採用 AES-256-GCM，密碼由你保管，開發者無法重設。可匯出或備份手動輸入或匯入的本機記錄；從 Apple 健康或 '
                          'Health Connect 讀取的記錄不包含在檔案中。JSON、CSV 和 Markdown 為明文。若使用雲端硬碟等服務，適用該服務政策。'),
                         ('離線與網路', '目前版本的健康益不發起網路請求，不收集使用統計，也不向伺服器傳送健康記錄或裝置識別碼。資料於本機處理，不需要帳號或伺服器。經授權仍可在本機唯讀取用系統健康資料；系統備份和使用者選擇的檔案儲存服務由相應系統或服務獨立管理。'),
                         ('管理與刪除',
                          '可在應用程式內編輯、刪除記錄。解除安裝可能移除本機資料；系統備份與手動匯出檔案需另外管理。開發者沒有遠端副本可查詢或刪除。 系統健康記錄須於原平台或來源 App '
                          '管理；健康益僅讀取，不會編輯或刪除原記錄。可於系統設定撤回讀取權限。'),
                         ('官網', '本站不嵌入分析或第三方追蹤程式，不要求輸入健康資料。託管服務可能依其政策處理必要的網路請求資訊。'),
                         ('聯絡及變更', '若有隱私疑問，可透過開發者主頁聯絡。功能或資料處理方式改變時，本聲明將於相應版本上線前更新。')],
             'faq': [('能自動同步嗎？',
                      '授權後可讀取 Apple 健康或 Health Connect 的既有支援記錄，但這並非跨平台同步。手動記錄可透過加密檔案在 iOS 與 Android '
                      '間交換，匯入只合併，不覆蓋既有記錄。'),
                     ('忘記檔案密碼怎麼辦？', '開發者無法找回。請分開保管密碼和備份檔案。'),
                     ('能拿來診斷嗎？', '健康益是個人記錄工具，不提供診斷、治療建議或醫學判斷。'),
                     ('支援哪些語言與系統？', '簡體中文、繁體中文、英語、日語、韓語及德語。支援 iOS / iPadOS 17 及以上、Android 10 及以上。iPad 提供原生自適應橫豎畫面，Apple 健康資料取決於系統版本、授權及該裝置上的記錄。'),
                     ('如何回報問題？', '透過開發者主頁聯絡，附上裝置型號、系統版本及重現步驟，請勿傳送真實健康資料或解密密碼。')],
             'dev': '開發與建置',
             'test': '測試與資料規約',
             'readme': '1.0 首發版本準備發布，商店公開狀態以實際審核結果為準。App 可離線使用，不發起網路請求、不收集使用統計或上傳健康記錄。',
             'contact': '開發者主頁',
             'notice': '僅供個人記錄，不提供醫學診斷或治療建議。',
             'hero_privacy': ('資料只留在裝置上', '無須帳號，不上傳健康記錄；手動輸入的資料可自行匯出加密備份。', '指標摘要', '長期趨勢')},
 'en': {'lang': 'en',
        'label': 'English',
        'name': 'HealthMore',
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
                      'Optionally connect Apple Health on iOS or iPadOS, or Health Connect on Android, grant access to '
                      'supported metrics, and see your existing measurements alongside manual records.'),
                     ('History and trends',
                      'Review day, week, month, half-year and year charts. Inspect and edit the original '
                      'records.'),
                     ('Your data stays yours', 'No account required. Store records locally, export an encrypted backup and manually merge it on another device. The app works entirely offline and sends no usage statistics.')],
        'gallery': 'See the whole picture',
        'gallerynote': 'Example data for illustration.',
        'captions': ['Metric summary', 'Uric acid trends', 'Lab categories', 'Encrypted backup'],
        'guide': [('Connect your health app',
                   'Choose whether to connect when first opening HealthMore. Select the types you allow the '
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
                   'Open Import & Export in Summary settings. Choose an encrypted .healthmore backup, set a '
                   'password and save the file. On the new device, select the file, enter the password, '
                   'review the preview and confirm the merge.')],
        'privacy': [('Scope',
                     'This statement covers HealthMore (application identifier com.ct106.healthmore), developed '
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
                     'Encrypted .healthmore files use AES-256-GCM. You keep the password; the developer '
                     'cannot reset it. Only local records entered manually or imported from files can be '
                     'exported or backed up; records read from Apple Health or Health Connect are excluded. '
                     'JSON, CSV and Markdown are unencrypted. External storage services you choose are '
                     'governed by their own policies.'),
                    ('Offline and network access', 'The current version of HealthMore makes no network requests and collects no usage statistics and transmits no health records or device identifiers to servers. Processing takes place on your device, without an account or server. Authorized system health data can still be read locally; operating-system backups and file storage services you choose are managed independently by their providers.'),
                    ('Access and deletion',
                     'You can edit and delete records in the app. Uninstalling may remove local app data; '
                     'manage system backups and exported files separately. The developer has no remote copy '
                     'to access or erase. Manage system health records in their original provider or source '
                     'app. HealthMore reads them without editing or deleting them; you may revoke read access '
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
                 'No. HealthMore is a personal recording tool, not a source of medical diagnosis or treatment '
                 'advice.'),
                ('Which languages and platforms are supported?',
                 'Simplified Chinese, Traditional Chinese, English, Japanese, Korean and German. Supports '
                 'iOS / iPadOS 17+ and Android 10+. iPad has a native adaptive portrait and landscape layout; Apple Health data depends on the OS, permissions and records available on the device.'),
                ('How do I report a problem?',
                 'Contact the developer through the developer homepage. Include device model, OS version and '
                 'steps to reproduce. Please do not send real health records or backup passwords.')],
        'dev': 'Development and builds',
        'test': 'Testing and data conventions',
        'readme': 'Version 1.0 is being prepared for release; store availability depends on review. The app works offline, makes no network requests, and collects no usage statistics and uploads no health records.',
        'contact': 'Developer homepage',
        'notice': 'For personal recording only. Not medical diagnosis or treatment advice.',
        'hero_privacy': ('Your health records stay on your device',
                         'No account or upload of health records. Export an encrypted backup of your '
                         'manually entered records yourself.',
                         'Metric summary',
                         'Long-term trends')},
 'ja': {'lang': 'ja',
        'label': '日本語',
        'name': 'HealthMore',
        'nav': ['ホーム', '使い方', 'プライバシー', 'サポート'],
        'headline': '標準の健康アプリで記録しにくい検査項目も。',
        'intro': '尿酸、クレアチニン、肝機能、脂質などの健診・検査値を手動で記録。Apple ヘルスケアまたは Health Connect '
                 'に接続すると、対応する既存記録と合わせて長期的な推移を確認できます。',
        'status': '個人の健康・検査記録',
        'cta': '使い方を見る',
        'feature_title': '健診・血液検査の結果を記録',
        'features': [('101 種類の測定項目', '肝機能、腎機能、脂質などを名称や略語で検索。標準の健康アプリに入力しにくい数値は独自の項目として追加できます。'),
                     ('標準の健康アプリに接続',
                      'iOS / iPadOS の Apple ヘルスケアまたは Android の Health Connect に任意で接続し、許可した対応項目の既存記録を手動の記録と合わせて表示します。'),
                     ('履歴とグラフ', '日・週・月・半年・年のグラフを表示。個別の記録も確認・編集できます。'),
                     ('データは自分の手元に', 'アカウント不要。端末内に記録し、暗号化バックアップを手動で別の端末に統合できます。 アプリは完全にオフラインで利用でき、利用統計を送信しません。')],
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
                   '概要の設定からインポート・エクスポートを開きます。暗号化 .healthmore '
                   'ファイルを選び、パスワードを設定して保存。新しい端末でファイルを選択し、パスワードを入力、内容を確認して統合します。')],
        'privacy': [('対象', '本声明は Tao Chen が開発した HealthMore（アプリ識別子 com.ct106.healthmore）および公式サイトに適用されます。'),
                    ('端末内データ',
                     'アプリは入力された項目の定義、測定値、単位、時刻、メモ、表示設定を端末に保存します。アカウントや広告 SDK は不要で、健康記録を開発者サーバーに送信しません。'),
                    ('健康アプリのデータと権限',
                     'Apple ヘルスケアまたは Health Connect '
                     'に任意で接続できます。身体測定、心拍、血圧、活動、睡眠、血糖など、許可した対応データだけを読み取ります。取得データは端末のメモリ上で表示するだけで、健康アプリへの書き込み、端末内データベースへの複製、開発者サーバーへの送信は行いません。システム設定から権限を取り消せます。iCloud '
                     'や異なるプラットフォーム間の自動同期には未対応です。Android のアプリ自動バックアップは無効、iOS '
                     'のシステムバックアップはシステム設定に従います。ファイル選択では指定したファイルのみ利用します。'),
                    ('入出力',
                     '暗号化 .healthmore ファイルは AES-256-GCM '
                     'を使用します。パスワードは自分で管理し、開発者は再設定できません。手動で記録またはファイルから取り込んだ端末内の記録のみバックアップやエクスポートの対象です。Apple '
                     'ヘルスケアや Health Connect から読み取った記録は含まれません。JSON、CSV、Markdown '
                     'は暗号化されません。外部ストレージサービスを利用する場合は、そのポリシーが適用されます。'),
                    ('オフラインとネットワーク', '現行版のHealthMoreはネットワーク通信を行わず、利用統計を収集せず、健康記録や端末識別子をサーバーへ送信しません。アカウントやサーバーは不要で、端末内で処理します。許可したシステムの健康データは端末内で読み取り専用で利用できます。OSのバックアップや選択したファイル保存サービスは各提供元が独立して管理します。'),
                    ('管理と削除',
                     '記録はアプリ内で編集・削除できます。アンインストールで端末内データが失われる場合があります。システムバックアップや書き出したファイルは別途管理してください。開発者に遠隔のコピーはありません。 '
                     '健康アプリの記録は元のプラットフォームや提供元アプリで管理します。HealthMore は読み取り専用で編集・削除を行いません。システム設定から権限を取り消せます。'),
                    ('ウェブサイト',
                     '本サイトにはアクセス解析や第三者の追跡スクリプトはなく、健康情報の入力を求めません。ホスティングサービスは各自の方針に従い必要な通信情報を処理することがあります。'),
                    ('お問い合わせと変更', 'プライバシーに関する質問は開発者ホームページからご連絡ください。取り扱いが変わる場合は、該当版の公開前に更新します。')],
        'faq': [('自動同期できますか？',
                 '許可後、Apple ヘルスケアや Health Connect の対応する既存記録を読み取れます。異なるプラットフォーム間の同期ではありません。手動記録は暗号化ファイルで iOS '
                 'と Android 間を移行でき、既存記録を上書きせずに統合します。'),
                ('パスワードを忘れたら？', '開発者は復元できません。ファイルとパスワードは別々に保管してください。'),
                ('診断に使えますか？', '個人の記録用で、診断や治療の助言は提供しません。'),
                ('対応言語と OS は？', '中国語（簡体・繁体）、英語、日本語、韓国語、ドイツ語。iOS / iPadOS 17 以降、Android 10 以降に対応。iPad では縦横の画面に適応します。Apple ヘルスケアのデータは OS、権限、端末にある記録に依存します。'),
                ('不具合の報告方法は？', '開発者ホームページから、端末名、OS、再現手順をご連絡ください。実際の健康記録やバックアップのパスワードは送らないでください。')],
        'dev': '開発・ビルド',
        'test': 'テストとデータ仕様',
        'readme': 'バージョン1.0はリリース準備中です。ストアでの公開は審査結果によります。オフラインで利用でき、通信や利用統計の収集、健康記録の送信は行いません。',
        'contact': '開発者ホームページ',
        'notice': '個人記録用です。診断や治療の助言は行いません。',
        'hero_privacy': ('健康記録は端末内に保存', 'アカウント不要。健康記録を送信せず、手動記録の暗号化バックアップを自分で作成できます。', '検査値の概要', '長期的な推移')},
 'ko': {'lang': 'ko',
        'label': '한국어',
        'name': 'HealthMore',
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
                      'iOS / iPadOS의 Apple 건강 또는 Android의 Health Connect에 선택적으로 연결하고, 허용한 지원 지표를 기존 기록과 함께 확인할 수 '
                      '있습니다.'),
                     ('기록과 추세', '일·주·월·반년·연간 차트를 확인하고 원본 기록을 조회하거나 수정합니다.'),
                     ('내 데이터는 내 손에', '계정 없이 기기에 저장합니다. 암호화 백업을 내보내 다른 기기에서 수동으로 병합할 수 있습니다. 앱은 완전히 오프라인으로 작동하며 사용 통계를 전송하지 않습니다.')],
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
                   '요약 설정에서 가져오기·내보내기를 엽니다. 암호화 .healthmore 파일을 선택해 암호를 설정하고 저장합니다. 새 기기에서 파일을 선택하고 암호를 입력한 후 '
                   '미리보기를 확인하여 병합합니다.')],
        'privacy': [('적용 범위', '본 방침은 Tao Chen이 개발한 HealthMore(앱 식별자 com.ct106.healthmore)과 공식 홈페이지에 적용됩니다.'),
                    ('기기 내 데이터',
                     '입력한 지표 정의, 측정값, 단위, 시간, 메모 및 표시 설정을 기기에 저장합니다. 계정이나 광고 SDK 없이 사용하며 건강 기록을 개발자 서버에 전송하지 '
                     '않습니다.'),
                    ('시스템 건강 데이터와 권한',
                     'Apple 건강 또는 Health Connect에 선택적으로 연결합니다. 신체 측정, 심박수, 혈압, 활동, 수면, 혈당 등 사용자가 허용한 지원 데이터만 '
                     '읽습니다. 플랫폼의 기존 기록은 기기 메모리에서 표시하는 데에만 사용하며, 원래 플랫폼에 쓰거나 앱 데이터베이스에 복사하거나 개발자 서버에 업로드하지 '
                     '않습니다. 시스템 설정에서 권한을 철회할 수 있습니다. iCloud 및 플랫폼 간 자동 동기화는 지원하지 않습니다. Android 앱 자동 백업은 '
                     '비활성화되어 있고 iOS 시스템 백업은 시스템 설정을 따릅니다. 시스템 파일 선택기에서는 선택한 파일에만 접근합니다.'),
                    ('가져오기 및 내보내기',
                     '암호화 .healthmore 파일은 AES-256-GCM을 사용합니다. 암호는 직접 관리하며 개발자는 재설정할 수 없습니다. 수동 입력 또는 파일 가져오기로 '
                     '만든 로컬 기록만 내보내거나 백업하며 Apple 건강 또는 Health Connect에서 읽은 기록은 제외합니다. JSON, CSV, Markdown은 '
                     '평문입니다. 외부 저장 서비스를 선택하면 해당 정책이 적용됩니다.'),
                    ('오프라인 및 네트워크', '현재 HealthMore은 네트워크 요청을 하지 않으며 사용 통계를 수집하지 않고 건강 기록이나 기기 식별자를 서버로 전송하지 않습니다. 계정이나 서버 없이 기기에서 처리합니다. 권한을 허용한 시스템 건강 데이터는 기기에서 읽기 전용으로 사용할 수 있으며 운영체제 백업과 선택한 파일 저장 서비스는 각 제공자가 별도로 관리합니다.'),
                    ('관리 및 삭제',
                     '앱 내에서 기록을 수정·삭제할 수 있습니다. 앱 제거 시 기기 내 데이터가 삭제될 수 있습니다. 시스템 백업 및 내보낸 파일은 별도로 관리해야 합니다. '
                     '개발자는 원격 사본을 보유하지 않습니다. 시스템 건강 기록은 원래 플랫폼이나 출처 앱에서 관리합니다. HealthMore은 읽기만 하며 편집 또는 삭제하지 '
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
                ('지원 언어와 OS는?', '중국어 간체·번체, 영어, 일본어, 한국어, 독일어. iOS / iPadOS 17+, Android 10+를 지원합니다. iPad 화면은 세로·가로 방향에 맞춰 조정되며 Apple 건강 데이터는 OS, 권한, 기기에 있는 기록에 따라 달라집니다.'),
                ('문제는 어떻게 신고하나요?', '개발자 홈페이지를 통해 기기 모델, OS 버전 및 재현 절차를 알려 주세요. 실제 건강 기록이나 암호는 보내지 마세요.')],
        'dev': '개발 및 빌드',
        'test': '테스트 및 데이터 규약',
        'readme': '버전 1.0 출시를 준비 중이며 스토어 공개 여부는 심사 결과에 따릅니다. 오프라인에서 사용할 수 있으며 네트워크 요청, 사용 통계 수집 또는 건강 기록 업로드를 하지 않습니다.',
        'contact': '개발자 홈페이지',
        'notice': '개인 기록용입니다. 의학적 진단이나 치료 조언을 제공하지 않습니다.',
        'hero_privacy': ('건강 기록은 기기에만 보관',
                         '계정이나 건강 기록 업로드 없이 사용하며 수동 기록의 암호화 백업을 직접 내보낼 수 있습니다.',
                         '지표 요약',
                         '장기 추이')},
 'de': {'lang': 'de',
        'label': 'Deutsch',
        'name': 'HealthMore',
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
                      'Verbinde optional Apple Health auf iOS / iPadOS oder Health Connect auf Android. Nach deiner '
                      'Freigabe siehst du unterstützte vorhandene Messungen zusammen mit deinen manuellen '
                      'Einträgen.'),
                     ('Verlauf und Trends',
                      'Zeige Tages-, Wochen-, Monats-, Halbjahres- und Jahresdiagramme an. Einzelne '
                      'Messungen lassen sich prüfen und bearbeiten.'),
                     ('Deine Daten bleiben bei dir', 'Kein Konto erforderlich. Daten lokal speichern, verschlüsselte Sicherungen exportieren und auf einem anderen Gerät manuell zusammenführen. Die App funktioniert vollständig offline und sendet keine Nutzungsstatistiken.')],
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
                   '.healthmore-Sicherung, vergib ein Passwort und speichere die Datei. Auf dem neuen Gerät '
                   'Datei auswählen, Passwort eingeben, Vorschau prüfen und Zusammenführung bestätigen.')],
        'privacy': [('Geltungsbereich',
                     'Diese Erklärung gilt für HealthMore (App-ID com.ct106.healthmore) von Tao Chen und seine '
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
                     'Verschlüsselte .healthmore-Dateien verwenden AES-256-GCM. Du verwaltest das Passwort '
                     'selbst; der Entwickler kann es nicht zurücksetzen. Nur manuell erfasste oder aus '
                     'Dateien importierte lokale Einträge sind in Exporten und Sicherungen enthalten; aus '
                     'Apple Health oder Health Connect gelesene Daten sind ausgeschlossen. JSON, CSV und '
                     'Markdown bleiben unverschlüsselt. Für gewählte externe Speicherdienste gelten deren '
                     'Richtlinien.'),
                    ('Offline und Netzwerkzugriff', 'Die aktuelle Version von HealthMore stellt keine Netzwerkanfragen und erfasst keine Nutzungsstatistiken und übermittelt weder Gesundheitsdaten noch Gerätekennungen an Server. Die Verarbeitung erfolgt ohne Konto und Server auf deinem Gerät. Freigegebene System-Gesundheitsdaten können weiterhin lokal gelesen werden; Systemsicherungen und selbst gewählte Dateispeicherdienste verwalten die jeweiligen Anbieter eigenständig.'),
                    ('Zugriff und Löschung',
                     'Einträge können in der App bearbeitet und gelöscht werden. Eine Deinstallation kann '
                     'lokale Daten entfernen. Systemsicherungen und exportierte Dateien müssen separat '
                     'verwaltet werden. Der Entwickler besitzt keine entfernte Kopie. '
                     'System-Gesundheitsdaten verwaltest du in der ursprünglichen Plattform oder Quell-App. '
                     'HealthMore liest sie nur und ändert oder löscht sie nicht. In den Systemeinstellungen '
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
                 'Nein. HealthMore ist ein persönliches Aufzeichnungswerkzeug und bietet keine Diagnose oder '
                 'Behandlungsempfehlung.'),
                ('Welche Sprachen und Systeme werden unterstützt?',
                 'Vereinfachtes und traditionelles Chinesisch, Englisch, Japanisch, Koreanisch und Deutsch. '
                 'Unterstützt iOS / iPadOS 17+ und Android 10+. Auf dem iPad passt sich das Layout an Hoch- und Querformat an; Apple-Health-Daten hängen von OS, Berechtigungen und vorhandenen Daten auf dem Gerät ab.'),
                ('Wie melde ich ein Problem?',
                 'Kontaktiere den Entwickler über seine Homepage und nenne Gerätemodell, OS-Version und '
                 'Schritte zur Reproduktion. Sende keine echten Gesundheitsdaten oder Passwörter.')],
        'dev': 'Entwicklung und Build',
        'test': 'Tests und Datenkonventionen',
        'readme': 'Version 1.0 wird zur Veröffentlichung vorbereitet; die Verfügbarkeit hängt von der Store-Prüfung ab. Die App funktioniert offline, stellt keine Netzwerkanfragen und erfasst keine Nutzungsstatistiken und lädt keine Gesundheitsdaten hoch.',
        'contact': 'Entwickler-Homepage',
        'notice': 'Nur zur persönlichen Aufzeichnung; keine Diagnose oder Behandlungsempfehlung.',
        'hero_privacy': ('Deine Gesundheitsdaten bleiben auf dem Gerät',
                         'Kein Konto und kein Upload von Gesundheitsdaten. Eine verschlüsselte Sicherung '
                         'deiner manuellen Einträge kannst du selbst exportieren.',
                         'Messwertübersicht',
                         'Langzeitverlauf')}}

# Website/README public product copy must reflect the currently distributed APK,
# not unreleased native changes. Advance PUBLIC_SUPPLEMENT_COUNT together with a
# verified release of the expanded catalogue (direct APK v1.0 code 6).
from pathlib import Path
import json
_CATALOG=json.loads((Path(__file__).resolve().parents[1]/'shared/metrics/v1.json').read_text())
PUBLIC_SUPPLEMENT_COUNT=100
SOURCE_SUPPLEMENT_COUNT=sum(x.get('supplemental') is True for x in _CATALOG) if all('supplemental' in x for x in _CATALOG) else PUBLIC_SUPPLEMENT_COUNT
assert SOURCE_SUPPLEMENT_COUNT >= PUBLIC_SUPPLEMENT_COUNT
_SUPPLEMENT_COUNT=PUBLIC_SUPPLEMENT_COUNT
_LOCK={
 'zh-Hans':('可在设置中启用应用锁，防止他人直接查看记录。','应用锁','在设置中打开应用锁，使用系统验证解锁。默认关闭，冷启动及退出到后台后重新进入应用时会锁定。','应用访问保护','应用锁为可选本地访问保护，默认关闭。启用及停用时由操作系统进行身份验证；应用不获取、不保存、不上传密码或生物识别信息。锁定时遮挡应用预览；Android 启用后还会禁止截图。此功能并非数据库加密，不随备份恢复。'),
 'zh-Hant':('可在設定中啟用 App 鎖定，防止他人直接查看記錄。','App 鎖定','在設定中啟用 App 鎖定，使用系統驗證解鎖。預設關閉，冷啟動與進入背景後重新開啟 App 時會鎖定。','App 存取保護','App 鎖定為可選的本機存取保護，預設關閉。啟用及停用時由作業系統進行身分驗證；App 不取得、不儲存、不上傳密碼或生物辨識資訊。鎖定時遮蔽 App 預覽；Android 啟用後亦會禁止截圖。此功能並非資料庫加密，不會隨備份還原。'),
 'en':('Enable App Lock in Settings to protect access to your records.','App Lock','Enable App Lock in Settings and unlock through system authentication. It is off by default and locks on cold launch and when returning from the background.','App access protection','App Lock is optional local access protection, off by default. The operating system handles authentication when enabling or disabling it; HealthMore does not obtain, store or upload passwords or biometric details. App previews are obscured while protected; Android also prevents screenshots when enabled. App Lock is not database encryption and is not restored from backups.'),
 'ja':('設定のアプリロックを有効にして、記録を他人に見られないようにできます。','アプリロック','設定でアプリロックを有効にし、システム認証でロックを解除できます。初期状態では無効で、起動時やバックグラウンドから戻る際にロックします。','アプリへのアクセス保護','アプリロックは任意の端末内アクセス保護機能で、初期状態では無効です。有効化・無効化の認証はOSが処理し、HealthMoreがパスワードや生体認証情報を取得・保存・送信することはありません。保護中はアプリのプレビューが隠れ、Androidではスクリーンショットも禁止されます。データベースの暗号化ではなく、バックアップから復元されません。'),
 'ko':('설정에서 앱 잠금을 켜 기록에 대한 접근을 보호할 수 있습니다.','앱 잠금','설정에서 앱 잠금을 켜고 시스템 인증으로 잠금을 해제하세요. 기본적으로 꺼져 있으며 앱을 새로 실행하거나 백그라운드에서 돌아올 때 잠깁니다.','앱 접근 보호','앱 잠금은 선택 가능한 기기 내 접근 보호 기능으로 기본적으로 꺼져 있습니다. 활성화 또는 비활성화 시 운영체제가 인증을 처리하며 HealthMore은 암호나 생체 인증 정보를 취득, 저장, 전송하지 않습니다. 보호 중 앱 미리보기가 가려지며 Android에서는 스크린샷도 차단됩니다. 데이터베이스 암호화 기능이 아니며 백업에서 복원되지 않습니다.'),
 'de':('Aktiviere die App-Sperre in den Einstellungen, um den Zugriff auf deine Einträge zu schützen.','App-Sperre','Aktiviere die App-Sperre in den Einstellungen und entsperre sie per Systemauthentifizierung. Sie ist standardmäßig aus und sperrt die App beim Kaltstart sowie bei der Rückkehr aus dem Hintergrund.','Zugriffsschutz der App','Die App-Sperre ist ein optionaler lokaler Zugriffsschutz und standardmäßig deaktiviert. Das Betriebssystem übernimmt die Authentifizierung beim Aktivieren oder Deaktivieren; HealthMore erfasst, speichert und übermittelt weder Passwörter noch biometrische Daten. Bei aktivem Schutz wird die App-Vorschau verdeckt; Android verhindert zusätzlich Screenshots. Die Funktion verschlüsselt die Datenbank nicht und wird nicht aus Sicherungen wiederhergestellt.')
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
 'zh-Hans':('系统健康数据显示默认关闭。','首次打开时，健康益会询问是否显示系统健康数据。开启后可选择连接 Apple 健康（iOS / iPadOS）或 Health Connect（Android），并在系统授权界面选择允许读取的数据。若选择以后再说或在设置关闭，只显示补充和自定义指标，不再查询系统健康数据或显示连接提示。可随时在设置中开启。关闭不会删除已有记录或撤销系统权限。','系统健康数据显示默认关闭；仅在主动开启后才访问系统健康平台，并且只读取已授权的数据。关闭后停止读取并隐藏系统指标，不删除已有本地记录，也不撤销系统授权。'),
 'zh-Hant':('系統健康資料顯示預設關閉。','首次開啟時，健康益會詢問是否顯示系統健康資料。啟用後可選擇連接 Apple 健康（iOS / iPadOS）或 Health Connect（Android），並於系統授權畫面選擇允許讀取的資料。若選擇稍後再說或在設定關閉，僅顯示補充及自訂指標，不再查詢系統健康資料或顯示連接提示。可隨時在設定啟用。關閉不會刪除既有記錄或撤回系統授權。','系統健康資料顯示預設關閉；須主動啟用才會存取系統健康平台，且僅讀取已授權的資料。關閉後停止讀取並隱藏系統指標，不刪除既有本機記錄，也不撤回系統授權。'),
 'en':('System health data is off by default.','On first launch, HealthMore asks whether you would like to show system health data. Enable it to connect Apple Health on iOS or iPadOS, or Health Connect on Android and select the data you allow the app to read in the system permission screen. If you choose Later or turn it off in Settings, only additional and custom metrics are shown, without querying the health platform or prompting you to connect. You can enable it later in Settings. Turning it off does not delete existing records or revoke system permissions.','Showing system health data is off by default. HealthMore accesses the health platform only after you choose to enable it, and reads only authorized data. Turning it off stops reading and hides system metrics without deleting local records or revoking system permissions.'),
 'ja':('システムの健康データは初期状態で非表示です。','初回起動時に、システムの健康データを表示するか確認します。有効にすると、iOSのApple ヘルスケアまたはAndroidのHealth Connectに接続し、システムの許可画面で読み取りを許可するデータを選択できます。「後で」または設定で無効にすると、補足項目とカスタム項目のみを表示し、健康プラットフォームへの問い合わせや接続の案内は行いません。設定からいつでも有効にできます。無効にしても既存記録の削除やシステムのアクセス権限の取り消しは行いません。','システムの健康データ表示は初期状態で無効です。ユーザーが有効にした場合のみ健康プラットフォームにアクセスし、許可されたデータのみを読み取ります。無効にすると読み取りを停止し、システムの健康項目を非表示にします。端末内の既存記録やシステムのアクセス権限は保持されます。'),
 'ko':('시스템 건강 데이터 표시는 기본적으로 꺼져 있습니다.','처음 실행하면 시스템 건강 데이터를 표시할지 묻습니다. 켜면 iOS / iPadOS의 Apple 건강 또는 Android의 Health Connect에 연결하고 시스템 권한 화면에서 읽기를 허용할 데이터를 선택할 수 있습니다. 나중에를 선택하거나 설정에서 끄면 보충 및 사용자 지정 지표만 표시하며 건강 플랫폼을 조회하거나 연결을 안내하지 않습니다. 설정에서 언제든지 다시 켤 수 있습니다. 끄더라도 기존 기록을 삭제하거나 시스템 권한을 취소하지 않습니다.','시스템 건강 데이터 표시는 기본적으로 꺼져 있습니다. 사용자가 켠 경우에만 건강 플랫폼에 접근하여 허용된 데이터를 읽습니다. 끄면 읽기를 중단하고 시스템 지표를 숨기지만 기존 기기 내 기록이나 시스템 권한은 유지됩니다.'),
 'de':('System-Gesundheitsdaten sind standardmäßig ausgeblendet.','Beim ersten Start fragt HealthMore, ob System-Gesundheitsdaten angezeigt werden sollen. Aktiviere die Anzeige, um auf iOS Apple Health oder auf Android Health Connect zu verbinden und im Systemdialog die freigegebenen Datentypen auszuwählen. Wenn du „Später“ wählst oder die Anzeige in den Einstellungen ausschaltest, erscheinen nur ergänzende und eigene Messgrößen, ohne Abfragen der Gesundheitsplattform oder Hinweise zur Verbindung. Die Anzeige lässt sich jederzeit in den Einstellungen aktivieren. Das Ausschalten löscht keine vorhandenen Einträge und widerruft keine Systemberechtigungen.','Die Anzeige von System-Gesundheitsdaten ist standardmäßig deaktiviert. HealthMore greift erst nach deiner Aktivierung auf die Gesundheitsplattform zu und liest ausschließlich freigegebene Daten. Beim Ausschalten werden keine weiteren Daten gelesen und System-Messgrößen ausgeblendet; vorhandene lokale Einträge und Systemberechtigungen bleiben erhalten.')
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
'zh-Hans':('{count} 项补充化验指标','涵盖血常规、肝肾功能、血脂、炎症等 14 类化验指标，可按名称或缩写搜索。开启系统健康数据后还能查看本平台支持的指标；也可创建自定义指标。'),
'zh-Hant':('{count} 項補充化驗指標','涵蓋血常規、肝腎功能、血脂、炎症等 14 類化驗指標，可按名稱或縮寫搜尋。啟用系統健康資料後還能檢視本平台支援的指標，也可建立自訂指標。'),
'en':('{count} additional lab metrics','Browse 14 categories, including blood counts, liver and kidney function, lipids and inflammation. Search names or abbreviations, add custom metrics and enable system health to view the supported metrics on your platform.'),
'ja':('{count} 種類の補足検査項目','血算、肝機能、腎機能、脂質、炎症など12の分類から、名称や略語で検査項目を検索できます。独自の項目を追加でき、システムの健康データを有効にすれば対応する項目も表示できます。'),
'ko':('{count}개 보충 검사 지표','혈구 검사, 간·신장 기능, 지질, 염증 등 12개 분류에서 이름이나 약어로 검색할 수 있습니다. 사용자 지정 지표도 추가할 수 있으며 시스템 건강 데이터를 켜면 해당 플랫폼에서 지원되는 지표도 볼 수 있습니다.'),
'de':('{count} ergänzende Laborwerte','Durchsuche 14 Kategorien wie Blutbild, Leber- und Nierenwerte, Blutfette und Entzündung nach Namen oder Abkürzungen. Lege eigene Messgrößen an und aktiviere System-Gesundheitsdaten, um unterstützte Werte auf deiner Plattform anzuzeigen.'),
}

for _locale,_content in L.items():
    _title,_description=_SUPPLEMENT[_locale]
    _content['features'][0]=(_title.format(count=_SUPPLEMENT_COUNT),_description)

# Verified quick-record entry points, not the independent list-editor workflow.
_QUICK_RECORD={'zh-Hans': '在指标详情的选项中，将常录指标添加到「快速记录」。在摘要中点对应的快速记录卡片，即可填写数值、单位、时间和备注。置顶指标用于查看最新值和趋势。', 'zh-Hant': '在指標詳情的選項中，將常用記錄項目加入「快速記錄」。在摘要中點擊對應卡片，即可輸入數值、單位、時間及備註。置頂指標可檢視最新值及趨勢。', 'en': 'In metric details, add a frequently logged metric to Quick Record from its options. Tap the corresponding Quick Record card in Summary to enter a value, unit, time and optional note. Pinned metrics show the latest value and trend.', 'ja': '項目の詳細画面のオプションから、よく記録する項目をクイック記録に追加します。概要のクイック記録カードをタップして値・単位・測定時刻・メモを入力します。ピン留めした項目は最新値や推移を確認できます。', 'ko': '지표 상세 화면의 옵션에서 자주 기록할 지표를 빠른 기록에 추가합니다. 요약에서 해당 빠른 기록 카드를 눌러 수치, 단위, 시간 및 메모를 입력합니다. 고정 지표에서는 최신값과 추세를 확인할 수 있습니다.', 'de': 'Füge in den Optionen der Messgrößendetails häufig erfasste Messgrößen zur Schnellerfassung hinzu. Tippe auf die entsprechende Karte in der Übersicht und erfasse Wert, Einheit, Zeitpunkt und eine optionale Notiz. Angeheftete Messgrößen zeigen den neuesten Wert und Verlauf.'}
for _locale,_content in L.items():
    _content["guide"][2]=(_content["guide"][2][0],_QUICK_RECORD[_locale])

DESKTOP = {
    'zh-Hans': ('小组件与快捷指令', '每个小组件只显示一个指标。iOS 长按小组件，轻点「编辑小组件」选指标。Android 添加时选择。查看多个指标请添加多个小组件。点读数查详情，点加号录入。Android 可长按应用图标，iOS 可在「快捷指令」中搜索健康益，保存或查询本地记录。iOS「快速记录」接收指标和数值，直接按当前时间新增记录，无需打开 App。未指定单位时使用该指标的偏好单位。要指定时间，请用「保存测量记录」。', '添加小组件后，他人可能看到所选指标名称、本地读数和时间。小组件可显示已连接且获授权的系统健康读数，仅在本机保留有限的显示预览，不写入本地记录库。应用锁会关闭桌面显示并阻止快捷指令读写。请留意其他快捷指令动作如何使用查询结果。'),
    'zh-Hant': ('小工具與捷徑', '每個小工具只顯示一個指標。iOS 長按並編輯小工具來選取指標，Android 新增時選取。檢視多個指標請新增多個小工具。點讀數看詳情，點加號輸入。Android 可長按圖示，iOS 可在「捷徑」搜尋健康益，儲存或查詢本機記錄。iOS「快速記錄」接收指標與數值，直接以目前時間新增記錄，無須開啟 App。未指定單位時使用該指標的偏好單位。另可指定時間儲存測量記錄。', '新增小工具後，他人可能看到所選指標名稱、本機讀數與時間。小工具可顯示已連接且獲授權的系統健康讀數，僅在本機保留有限的顯示預覽，不寫入本機記錄庫。應用程式鎖會關閉顯示並阻止捷徑讀寫。請留意其他捷徑動作如何使用查詢結果。'),
    'en': ('Widgets and shortcuts', 'Each widget displays one metric. On iOS, touch and hold the widget and choose Edit Widget. On Android, select the metric when adding the widget. Add another widget for each additional metric. Tap a value for details or + to log. On Android, long-press the app icon. On iOS, search for HealthMore in Shortcuts to save or query local records. On iOS, Quick record takes a metric and value and saves a new reading at the current time without opening the app. It defaults to your preferred unit. Use Save measurement to specify a time.', 'After adding a widget, others may see the selected metric name, local readings and times. Widgets may show authorized system health readings through a limited on-device display preview, never copied into the local records database. App lock disables display and blocks shortcut reads and writes. Review how subsequent Shortcuts actions use results.'),
    'ja': ('ウィジェットとショートカット', 'ウィジェットごとに1項目を表示します。iOSでは長押ししてウィジェットを編集し、Androidでは追加時に項目を選びます。複数の項目にはウィジェットを追加します。数値で詳細、＋で入力を開きます。Androidはアイコンを長押し、iOSはショートカットでHealthMoreを検索すると端末内の記録を保存・検索できます。iOSのクイック記録では項目と値を指定すると、アプリを開かずに現在時刻で記録を追加できます。単位は既定で選択済みの単位を使います。測定時刻を指定して保存することもできます。', 'ウィジェットを追加すると他の人に選んだ項目名、端末内の測定値と時刻が見える場合があります。許可されたシステムの健康データも端末上の限定的な表示用プレビューとして表示し、ローカル記録には保存しません。アプリロックで表示とショートカットの読み書きが無効になります。後続のアクションによる結果の利用にご注意ください。'),
    'ko': ('위젯 및 단축어', '위젯마다 한 항목만 표시합니다. iOS에서는 위젯을 길게 눌러 편집하고 Android에서는 추가할 때 선택하세요. 여러 항목을 보려면 위젯을 더 추가하세요. 값을 누르면 상세 화면이, +를 누르면 입력 화면이 열립니다. Android에서는 아이콘을 길게 누르세요. iOS에서는 단축어에서 HealthMore을 검색해 로컬 기록을 저장하거나 조회하세요. iOS 빠른 기록에서 항목과 값을 지정하면 앱을 열지 않고 현재 시각으로 새 기록을 저장합니다. 단위를 생략하면 선호 단위를 사용합니다. 측정 시각을 지정하여 저장할 수도 있습니다.', '위젯을 추가하면 다른 사람에게 선택한 항목 이름, 로컬 측정값과 시간이 보일 수 있습니다. 연결하고 허용한 시스템 건강 데이터는 기기 내 제한된 표시용 미리보기로 나타나며 로컬 기록에 저장되지 않습니다. 앱 잠금은 표시와 단축어 읽기 및 쓰기를 차단합니다. 다음 동작이 결과를 어떻게 사용하는지 확인하세요.'),
    'de': ('Widgets und Kurzbefehle', 'Jedes Widget zeigt eine Messgröße. Halte unter iOS das Widget gedrückt und bearbeite es. Unter Android wählst du die Messgröße beim Hinzufügen. Füge für jede weitere Messgröße ein Widget hinzu. Tippe für Details auf den Wert und zur Eingabe auf +. Halte unter Android das App-Symbol gedrückt. Suche unter iOS in Kurzbefehle nach HealthMore, um lokale Werte zu speichern oder abzufragen. Unter iOS speichert der Schnelleintrag Messgröße und Wert zur aktuellen Uhrzeit, ohne die App zu öffnen. Standardmäßig gilt die bevorzugte Einheit. Beim Speichern einer Messung lässt sich auch die Uhrzeit angeben.', 'Nach dem Hinzufügen eines Widgets können andere den Namen der gewählten Messgröße, lokale Messwerte und Zeiten sehen. Autorisierte Systemgesundheitsdaten können als begrenzte lokale Anzeigevorschau erscheinen, ohne in der lokalen Datensatzdatenbank gespeichert zu werden. Die App-Sperre deaktiviert die Anzeige und sperrt Lese- und Schreibzugriffe über Kurzbefehle. Prüfe, wie Folgeaktionen die Ergebnisse nutzen.'),
}
for lang, (title, usage, privacy) in DESKTOP.items():
    L[lang]["guide"].append((title, usage))
    L[lang]["privacy"].append((title, privacy))

# Preserve the earlier encrypted-file extension as an accepted import format.
_LEGACY_BACKUP={'zh-Hans': '新备份扩展名为 .healthmore，仍可导入旧 .healthset 文件。', 'zh-Hant': '新備份副檔名為 .healthmore，仍可匯入舊 .healthset 檔案。', 'en': 'New backups use .healthmore; existing .healthset encrypted backups can still be imported.', 'ja': '新しいバックアップは .healthmore 形式ですが、従来の .healthset ファイルも読み込めます。', 'ko': '새 백업은 .healthmore 확장자를 사용하지만 기존 .healthset 파일도 가져올 수 있습니다.', 'de': 'Neue Sicherungen verwenden .healthmore; bestehende .healthset-Sicherungen können weiterhin importiert werden.'}
for _locale,_content in L.items():
    _title,_description=_content["guide"][5]
    _content["guide"][5]=(_title,_description+" "+_LEGACY_BACKUP[_locale])

_NATIVE_MEASUREMENTS = {
    'zh-Hans': ('血压', '一次输入收缩压和舒张压，共用测量时间和备注。原有单项记录保留，不自动配对。系统数据只读。'),
    'zh-Hant': ('血壓', '一次輸入收縮壓和舒張壓，共用測量時間和備註。原有單項紀錄保留，不自動配對。系統資料唯讀。'),
    'en': ('Blood pressure', 'Enter systolic and diastolic pressure together with one timestamp and note. Older individual readings stay separate. System records are read-only.'),
    'ja': ('血圧', '収縮期と拡張期の血圧を同じ測定日時とメモで記録します。過去の単独記録は統合されません。システムのデータは読み取り専用です。'),
    'ko': ('혈압', '수축기와 이완기 혈압을 같은 측정 시간과 메모로 함께 기록합니다. 이전 개별 기록은 그대로 유지됩니다. 시스템 기록은 읽기 전용입니다.'),
    'de': ('Blutdruck', 'Erfasse den systolischen und diastolischen Wert mit gemeinsamer Uhrzeit und Notiz. Frühere Einzelwerte bleiben getrennt. Systemdaten sind schreibgeschützt.'),
}
for _locale, _entry in _NATIVE_MEASUREMENTS.items():
    L[_locale]["guide"].append(_entry)

# The report workspace is distinct from recoverable local-data backups.
_REPORT_EXPORT = {
 'zh-Hans': (
  '独立数据导出', '按时间、指标和来源生成 PDF 健康报告、Markdown 分析文档、CSV、XLSX、JSON 或 PNG 分享卡，全部在本机处理。',
  '导出报告', '打开底部「导出」，选择常用方案或文件格式，确认数据范围、单位和内容，再生成、预览、保存或分享。默认只包含本机记录；如需包含已授权的系统健康记录，须单独选择确认。备注默认不包含。',
  '从摘要右上角打开「设置」，选择备份与恢复。创建加密 .healthmore 文件并设置密码；新设备选择文件导入，输入密码、预览并确认合并。旧 .healthset 文件仍可导入。',
  '加密 .healthmore 完整备份使用 AES-256-GCM，密码由你保管且无法由开发者重置。迁移备份只包含应用自身的本机记录及需要恢复的配置，不包含系统健康原始记录或系统授权。普通报告默认仅本机记录，可在明确选择后包含获准读取的系统健康数据；备注默认排除。报告在设备上生成，可临时保存在受保护的本机应用目录，由你主动保存或分享；普通报告不是加密备份。若选择云盘等外部服务，其处理受该服务政策约束。',
  '平台数据在设备内存中用于展示及用户明确请求的本地报告，不写入健康平台，不复制进应用本地数据库，不上传开发者服务器。'
 ),
 'zh-Hant': (
  '獨立資料匯出', '依時間、指標及來源產生 PDF 健康報告、Markdown 分析文件、CSV、XLSX、JSON 或 PNG 分享卡，全部在裝置上處理。',
  '匯出報告', '開啟底部「匯出」，選擇常用方案或檔案格式，確認資料範圍、單位與內容，再產生、預覽、儲存或分享。預設只包含本機記錄；若要包含已授權的系統健康記錄，須另外選擇確認。備註預設不包含。',
  '從摘要右上角開啟「設定」，選擇備份與還原。建立加密 .healthmore 檔案並設定密碼；新裝置選擇檔案匯入，輸入密碼、預覽並確認合併。仍可匯入舊 .healthset 檔案。',
  '加密 .healthmore 完整備份使用 AES-256-GCM，密碼由你保管，開發者無法重設。遷移備份只包含應用程式自己的本機記錄及需復原的設定，不包含系統健康原始記錄或系統授權。一般報告預設只包含本機記錄，可在明確選擇後包含獲准讀取的系統健康資料；備註預設排除。報告於裝置上產生，可暫存在受保護的本機應用程式目錄，並由你主動儲存或分享。一般報告不是加密備份。外部儲存服務適用各自的政策。',
  '平台資料在裝置記憶體中用於顯示及使用者明確要求的本機報告，不寫入健康平台、不複製至 App 本機資料庫，也不上傳開發者伺服器。'
 ),
 'en': (
  'Dedicated export workspace', 'Create PDF health reports, Markdown analysis documents, CSV, XLSX, JSON or PNG cards by date, metric and source, entirely on your device.',
  'Export a report', 'Open Export in the main navigation. Choose a preset or file format, review the data range, units and contents, then create, preview, save or share the file. Only local records are included by default. Including readable system health records requires an explicit choice and confirmation. Notes are excluded by default.',
  'Open Settings from Summary, then choose Backup & restore. Create an encrypted .healthmore file and set a password. On a new device, select the file, enter the password, review and confirm the merge. Existing .healthset backups can still be imported.',
  'Encrypted .healthmore backups use AES-256-GCM; you keep the password and the developer cannot reset it. Migration backups include the app’s own local records and recoverable settings, not system health source records or permissions. Ordinary reports include local records by default and can include authorized system health records only when you explicitly choose them. Notes are excluded by default. Reports are generated on your device and may be temporarily retained in protected private app storage. You choose when and where to save or share them. Ordinary reports are not encrypted backups. External storage services are governed by their own policies.',
  'Provider records are processed in memory for display and explicitly requested local reports: they are not written back to the provider, copied into the app database or uploaded to a developer server.'
 ),
 'ja': (
  'データの書き出し', '日付、項目、データの取得元を選び、PDF 健康レポート、Markdown 分析文書、CSV、XLSX、JSON、PNG カードを端末内で作成できます。',
  'レポートの書き出し', 'メインナビゲーションの「エクスポート」を開き、テンプレートまたは形式を選び、範囲・単位・内容を確認して作成します。プレビュー、保存、共有ができます。初期設定では端末内の記録のみ対象とし、許可済みの健康データを含める場合は明示的な選択と確認が必要です。メモは初期設定で含めません。',
  '概要から設定を開き、バックアップと復元を選びます。暗号化 .healthmore ファイルを作成してパスワードを設定し、新しい端末でファイルを選択、パスワードを入力して確認・統合します。従来の .healthset ファイルも読み込めます。',
  '暗号化 .healthmore バックアップは AES-256-GCM を使用します。パスワードは自分で管理し、開発者は再設定できません。移行用バックアップにはアプリ独自の端末内記録と復元可能な設定のみを含め、システムの健康データや権限は含めません。通常のレポートは既定で端末内記録のみを含み、明示的に選んだ場合は読み取りが許可された健康データも含められます。メモは既定で含めません。レポートは端末内で作成し、保護されたアプリ専用領域に一時保存されることがあります。保存先や共有は利用者が選択します。通常レポートは暗号化バックアップではありません。外部ストレージには各サービスの規約が適用されます。',
  '取得データは端末のメモリ上で表示および明示的に要求されたローカルレポートのために処理し、健康アプリへの書き込み、端末内データベースへの複製、開発者サーバーへの送信は行いません。'
 ),
 'ko': (
  '독립 내보내기', '시간, 지표 및 출처를 선택해 PDF 건강 보고서, Markdown 분석 문서, CSV, XLSX, JSON 또는 PNG 카드를 기기에서 생성할 수 있습니다.',
  '보고서 내보내기', '기본 탐색의 내보내기를 열고 사전 설정 또는 파일 형식을 선택하세요. 데이터 범위, 단위 및 내용을 확인한 뒤 생성, 미리보기, 저장 또는 공유할 수 있습니다. 기본적으로 로컬 기록만 포함됩니다. 승인된 시스템 건강 데이터를 포함하려면 명시적으로 선택하고 확인해야 합니다. 메모는 기본적으로 제외됩니다.',
  '요약에서 설정을 열고 백업 및 복원을 선택합니다. 암호화 .healthmore 파일과 암호를 만들고 새 기기에서 파일을 선택해 암호 입력, 미리보기 및 병합을 확인합니다. 기존 .healthset 파일도 가져올 수 있습니다.',
  '암호화 .healthmore 백업은 AES-256-GCM을 사용합니다. 암호는 사용자가 보관하며 개발자는 재설정할 수 없습니다. 기기 변경용 백업에는 앱 자체의 로컬 기록과 복원 가능한 설정만 포함되며 시스템 건강 기록 및 권한은 제외됩니다. 일반 보고서에는 기본적으로 로컬 기록만 포함되며 명시적으로 선택한 경우 승인된 시스템 건강 데이터도 포함할 수 있습니다. 메모는 기본적으로 제외됩니다. 보고서는 기기에서 생성되며 보호된 앱 전용 저장소에 임시 보관될 수 있습니다. 저장 또는 공유 대상은 사용자가 결정합니다. 일반 보고서는 암호화 백업이 아닙니다. 외부 저장 서비스에는 각 서비스의 정책이 적용됩니다.',
  '제공자 기록은 화면 표시 및 명시적으로 요청된 로컬 보고서를 위해 기기의 메모리에서 처리하며 원본 제공자에 기록하거나 앱 데이터베이스에 복사하거나 개발자 서버로 전송하지 않습니다.'
 ),
 'de': (
  'Eigener Exportbereich', 'Erstelle PDF-Gesundheitsberichte, Markdown-Analysedokumente, CSV-, XLSX-, JSON-Dateien oder PNG-Karten nach Zeitraum, Messgröße und Quelle – vollständig auf deinem Gerät.',
  'Bericht exportieren', 'Öffne Export in der Hauptnavigation. Wähle eine Vorlage oder ein Dateiformat, prüfe den Datenbereich, Einheiten und Inhalt und erstelle, betrachte, speichere oder teile die Datei. Standardmäßig werden nur lokale Einträge berücksichtigt. Lesbare Systemgesundheitsdaten erfordern eine ausdrückliche Auswahl und Bestätigung. Notizen sind standardmäßig ausgeschlossen.',
  'Öffne die Einstellungen in der Übersicht und wähle Sicherung & Wiederherstellung. Erstelle eine verschlüsselte .healthmore-Datei mit Passwort. Auf dem neuen Gerät wählst du die Datei aus, gibst das Passwort ein, prüfst und bestätigst das Zusammenführen. Bestehende .healthset-Dateien können weiterhin importiert werden.',
  'Verschlüsselte .healthmore-Sicherungen verwenden AES-256-GCM. Du verwahrst dein Passwort; der Entwickler kann es nicht zurücksetzen. Sicherungen zur Migration enthalten nur eigene lokale App-Einträge und wiederherstellbare Einstellungen, keine Systemgesundheitsdaten oder Berechtigungen. Normale Berichte enthalten standardmäßig lokale Einträge; ausdrücklich ausgewählte, lesbare Systemgesundheitsdaten können einbezogen werden. Notizen sind standardmäßig ausgeschlossen. Berichte entstehen auf dem Gerät und können vorübergehend im geschützten privaten App-Speicher verbleiben. Du entscheidest, wann und wohin du sie speicherst oder teilst. Normale Berichte sind keine verschlüsselten Sicherungen. Für externe Speicherdienste gelten deren eigene Richtlinien.',
  'Anbieterdaten werden im Gerätespeicher zur Anzeige und für ausdrücklich angeforderte lokale Berichte verarbeitet; sie werden nicht an den Anbieter zurückgeschrieben, in die App-Datenbank kopiert oder an einen Entwicklerserver übertragen.'
 )
}
for _locale,_copy in _REPORT_EXPORT.items():
    if _locale not in L: continue
    _content=L[_locale]
    _feature,_feature_text,_title,_guide,_backup,_privacy,_system=_copy
    _content['features'].append((_feature,_feature_text))
    _content['guide'].insert(5,(_title,_guide))
    _content['guide'][6]=(_content['guide'][6][0],_backup)
    _p_title,_p_data=_content['privacy'][3]
    _system_replacements={
        'zh-Hans': ('平台数据仅在设备内存中用于展示，不写入健康平台，不复制进应用本地数据库，不上传开发者服务器。',),
        'zh-Hant': ('平台資料僅在裝置記憶體中用於顯示，不寫入健康平台、不複製至 App 本機資料庫，也不上傳開發者伺服器。',),
        'en': ('Provider records are displayed in memory on your device: they are not written back to the provider, copied into the app database or uploaded to a developer server.',),
        'ja': ('取得データは端末のメモリ上で表示するだけで、健康アプリへの書き込み、端末内データベースへの複製、開発者サーバーへの送信は行いません。',),
        'ko': ('플랫폼의 기존 기록은 기기 메모리에서 표시하는 데에만 사용하며, 원래 플랫폼에 쓰거나 앱 데이터베이스에 복사하거나 개발자 서버에 업로드하지 않습니다.',),
        'de': ('Diese Daten werden nur im Gerätespeicher angezeigt, nicht in den Anbieter zurückgeschrieben, in die App-Datenbank kopiert oder an Entwickler-Server gesendet.',)
    }
    for _old in _system_replacements.get(_locale,()):
        if _old in _p_data: _p_data=_p_data.replace(_old,_system)
    _content['privacy'][3]=(_p_title,_p_data)
    _content['privacy'][4]=(_content['privacy'][4][0],_privacy)

# Distribution-channel privacy: only direct Android APK has a manual update check.
# Keep the rest of each locale's existing data and backup policy unchanged.
_UPDATE_COPY = {
 'zh-Hans': (
  '当前版本的健康益不发起网络请求，不收集使用统计，也不向服务器发送健康记录或设备标识。',
  '健康益不收集使用统计，也不向服务器发送健康记录或设备标识。iOS 和 Google Play 版不会主动联网。Android 官网 APK 仅在你主动点击「检查更新」时，向 https://healthmore.ct106.com/download/update_android.json 发出 HTTPS GET 请求，只获取版本信息；服务器普通连接日志可能包含 IP 地址和 User-Agent。没有后台联网。选择下载新版时，由系统浏览器下载。',
  '应用可离线使用，不发起网络请求，不收集使用统计或上传健康记录。',
  '应用可离线使用，不收集使用统计或上传健康记录。',
  '如何更新',
  'iOS 与 Google Play 版通过各自商店更新。官网 Android APK 版可在设置中主动检查更新，点击下载后由系统浏览器下载。此操作仅获取版本信息。不同渠道的 APK 签名可能不同，请沿用原安装渠道更新；不要为了切换渠道卸载应用，以免丢失本地记录，先做好加密备份。'
 ),
 'zh-Hant': (
  '目前版本的健康益不發起網路請求，不收集使用統計，也不向伺服器傳送健康記錄或裝置識別碼。',
  '健康益不收集使用統計，也不向伺服器傳送健康記錄或裝置識別碼。iOS 和 Google Play 版不會主動連網。Android 官網 APK 僅在你主動點選「檢查更新」時，向 https://healthmore.ct106.com/download/update_android.json 發出 HTTPS GET 請求，只取得版本資訊；伺服器一般連線日誌可能包含 IP 位址及 User-Agent。沒有背景連網。選擇下載新版時，由系統瀏覽器下載。',
  'App 可離線使用，不發起網路請求、不收集使用統計或上傳健康記錄。',
  'App 可離線使用，不收集使用統計或上傳健康記錄。',
  '如何更新',
  'iOS 與 Google Play 版透過各自商店更新。官網 Android APK 版可在設定中主動檢查更新，點選下載後由系統瀏覽器下載。此操作僅取得版本資訊。不同管道的 APK 簽章可能不同，請沿用原安裝管道更新；不要為了切換管道解除安裝 App，以免遺失本機記錄，請先做好加密備份。'
 ),
 'en': (
  'The current version of HealthMore makes no network requests and collects no usage statistics and transmits no health records or device identifiers to servers.',
  'HealthMore collects no usage statistics and sends no health records or device identifiers to servers. The iOS and Google Play versions make no network requests. Only when you explicitly tap Check for updates in the direct Android APK does the app make an HTTPS GET request to https://healthmore.ct106.com/download/update_android.json, retrieving version information only. Ordinary server connection logs may contain your IP address and User-Agent. There is no background networking. Choosing to download a new version opens the system browser.',
  'The app works offline, makes no network requests, and collects no usage statistics and uploads no health records.',
  'The app works offline, collects no usage statistics, and uploads no health records.',
  'How do I update?',
  'Update iOS and Google Play versions through their respective stores. In the direct Android APK version, you can manually check for updates in Settings; selecting a download opens the system browser. The check retrieves version information only. APK signing keys may differ between distribution channels, so continue updating through your original channel. Do not uninstall just to switch channels, because that may delete local records. Make an encrypted backup first.'
 ),
 'ja': (
  '現行版のHealthMoreはネットワーク通信を行わず、利用統計を収集せず、健康記録や端末識別子をサーバーへ送信しません。',
  'HealthMoreは利用統計を収集せず、健康記録や端末識別子をサーバーへ送信しません。iOS版とGoogle Play版から通信は行いません。公式サイトのAndroid APK版のみ、ユーザーが「アップデートを確認」を明示的に選択したときに https://healthmore.ct106.com/download/update_android.json へHTTPS GETリクエストを送り、バージョン情報だけを取得します。通常のサーバー接続ログにはIPアドレスやUser-Agentが含まれる場合があります。バックグラウンド通信はありません。新しい版のダウンロードを選ぶとシステムブラウザーが開きます。',
  'オフラインで利用でき、通信や利用統計の収集、健康記録の送信は行いません。',
  'オフラインで利用でき、利用統計の収集や健康記録の送信は行いません。',
  'アップデート方法',
  'iOS版とGoogle Play版は各ストアで更新してください。公式サイトのAndroid APK版では設定から手動でアップデートを確認し、ダウンロードを選ぶとシステムブラウザーが開きます。確認ではバージョン情報だけを取得します。配布経路によってAPKの署名が異なる場合があります。最初にインストールした経路で更新を続けてください。経路を切り替えるためのアンインストールは端末内の記録が失われるおそれがあるので避け、先に暗号化バックアップを作成してください。'
 ),
 'ko': (
  '현재 HealthMore은 네트워크 요청을 하지 않으며 사용 통계를 수집하지 않고 건강 기록이나 기기 식별자를 서버로 전송하지 않습니다.',
  'HealthMore은 사용 통계를 수집하지 않고 건강 기록이나 기기 식별자를 서버로 전송하지 않습니다. iOS 및 Google Play 버전은 네트워크 요청을 하지 않습니다. 공식 웹사이트의 Android APK 버전에서 사용자가 직접 업데이트 확인을 선택할 때만 https://healthmore.ct106.com/download/update_android.json 으로 HTTPS GET 요청을 보내 버전 정보만 가져옵니다. 일반 서버 연결 로그에는 IP 주소와 User-Agent가 포함될 수 있습니다. 백그라운드 네트워크 연결은 없습니다. 새 버전 다운로드를 선택하면 시스템 브라우저가 열립니다.',
  '오프라인에서 사용할 수 있으며 네트워크 요청, 사용 통계 수집 또는 건강 기록 업로드를 하지 않습니다.',
  '오프라인에서 사용할 수 있으며 사용 통계를 수집하거나 건강 기록을 업로드하지 않습니다.',
  '업데이트 방법',
  'iOS와 Google Play 버전은 각 스토어에서 업데이트하세요. 공식 웹사이트 Android APK 버전은 설정에서 수동으로 업데이트를 확인하고 다운로드를 선택하면 시스템 브라우저가 열립니다. 확인은 버전 정보만 가져옵니다. 배포 경로에 따라 APK 서명이 다를 수 있으므로 처음 설치한 경로를 계속 이용하세요. 경로를 바꾸기 위해 앱을 삭제하면 로컬 기록을 잃을 수 있으니 먼저 암호화된 백업을 만들고 앱 삭제를 피하세요.'
 ),
 'de': (
  'Die aktuelle Version von HealthMore stellt keine Netzwerkanfragen und erfasst keine Nutzungsstatistiken und übermittelt weder Gesundheitsdaten noch Gerätekennungen an Server.',
  'HealthMore erfasst keine Nutzungsstatistiken und übermittelt weder Gesundheitsdaten noch Gerätekennungen an Server. Die iOS- und Google-Play-Versionen stellen keine Netzwerkanfragen. Nur wenn du in der Android-APK von der Website ausdrücklich „Auf Updates prüfen“ auswählst, sendet die App eine HTTPS-GET-Anfrage an https://healthmore.ct106.com/download/update_android.json und ruft ausschließlich Versionsinformationen ab. Übliche Server-Verbindungsprotokolle können IP-Adresse und User-Agent enthalten. Es gibt keine Netzwerkzugriffe im Hintergrund. Wenn du eine neue Version herunterladen möchtest, öffnet sich der Systembrowser.',
  'Die App funktioniert offline, stellt keine Netzwerkanfragen und erfasst keine Nutzungsstatistiken und lädt keine Gesundheitsdaten hoch.',
  'Die App funktioniert offline, erfasst keine Nutzungsstatistiken und lädt keine Gesundheitsdaten hoch.',
  'Wie aktualisiere ich die App?',
  'Aktualisiere iOS- und Google-Play-Versionen über den jeweiligen Store. In der Android-APK von der Website kannst du in den Einstellungen manuell nach Updates suchen; der Download öffnet den Systembrowser. Die Prüfung ruft ausschließlich Versionsinformationen ab. APK-Signaturen können sich je nach Vertriebskanal unterscheiden. Aktualisiere deshalb weiterhin über deinen ursprünglichen Kanal. Deinstalliere die App nicht nur zum Kanalwechsel, da dabei lokale Daten verloren gehen können. Erstelle zuerst eine verschlüsselte Sicherung.'
 ),
}
for _locale, (_old_policy, _policy, _old_readme, _readme, _update_title, _update_help) in _UPDATE_COPY.items():
    _d = L[_locale]
    _i = next(i for i, (_, body) in enumerate(_d['privacy']) if _old_policy in body)
    _t, _b = _d['privacy'][_i]
    _d['privacy'][_i] = (_t, _b.replace(_old_policy, _policy))
    assert _old_readme in _d['readme']
    _d['readme'] = _d['readme'].replace(_old_readme, _readme)
    _d['guide'].append((_update_title, _update_help))
    _d['faq'].append((_update_title, _update_help))
    _d['distribution_privacy'] = _policy
    _d['distribution_help'] = _update_help

# Website-only Cloudflare Web Analytics; native apps still collect no usage statistics.
_WEB_ANALYTICS_POLICY = {
 'zh-Hans': ('官网', '官网使用 Cloudflare Web Analytics 统计网页访问量、来源和页面性能等汇总信息，以改善网站。本站不要求输入健康资料；这项网站统计不会读取或传输应用中的健康记录，也不用于应用使用统计。托管及统计服务可能依其政策处理必要的网络请求信息。'),
 'zh-Hant': ('官網', '官網使用 Cloudflare Web Analytics 統計網頁造訪量、來源和頁面效能等彙總資訊，以改善網站。本站不要求輸入健康資料；這項網站統計不會讀取或傳輸 App 中的健康記錄，也不用於 App 使用統計。託管及統計服務可能依其政策處理必要的網路請求資訊。'),
 'en': ('Website', 'The website uses Cloudflare Web Analytics to measure aggregate page visits, referrers and page performance to improve the site. The website does not request health data. Website measurement does not access or transmit any health records from the app, and is not used for in-app usage analytics. Hosting and analytics services may process necessary network request information under their own policies.'),
 'ja': ('ウェブサイト', '公式サイトでは、改善のため Cloudflare Web Analytics を使用してページの閲覧数、参照元、表示性能などの集計情報を測定します。健康情報の入力を求めることはなく、アプリ内の健康記録の読み取り・送信やアプリの利用統計には使用しません。ホスティングおよび解析サービスは各自の方針に従い必要な通信情報を処理することがあります。'),
 'ko': ('웹사이트', '공식 웹사이트는 사이트 개선을 위해 Cloudflare Web Analytics로 페이지 방문수, 유입 경로, 페이지 성능 등의 집계 정보를 측정합니다. 건강 정보 입력을 요구하지 않으며 앱 내 건강 기록을 읽거나 전송하지 않고 앱 사용 통계에도 사용하지 않습니다. 호스팅 및 분석 서비스는 자체 정책에 따라 필요한 통신 정보를 처리할 수 있습니다.'),
 'de': ('Website', 'Die Website nutzt Cloudflare Web Analytics, um aggregierte Seitenaufrufe, Verweisquellen und Seitenleistung zur Verbesserung der Website zu messen. Die Website fragt keine Gesundheitsdaten ab. Dabei werden keine Gesundheitsdaten der App gelesen oder übertragen und keine App-Nutzungsstatistiken erhoben. Hosting- und Analysedienste können notwendige Netzwerk-Anfragedaten nach eigenen Richtlinien verarbeiten.')
}
for _locale, (_section, _policy) in _WEB_ANALYTICS_POLICY.items():
    _entries = L[_locale]['privacy']
    _i = next(i for i, (title, _) in enumerate(_entries) if title == _section)
    _entries[_i] = (_section, _policy)

# Local reminder features and scheduling constraints, shared by all six websites/READMEs.
REMINDERS = {
 'zh-Hans': (
  '记录提醒与通知',
  '为每个指标设置多条本地记录提醒，支持单次及自定义按日、周、月重复；点击通知打开对应指标的记录入口。可随时暂停、启用、编辑或删除，不需要联网。',
  '每个指标可设置多条本地记录提醒。在指标详情中添加提醒，设置日期和时间，选择单次、每天或每 N 天、每周或每 N 周（选星期）、每月或每 N 月（选日期），重复提醒还可设置结束日期。可启停、编辑或删除每条提醒，点击通知进入相应指标的记录入口。提醒在设备上安排，不需要联网，也不发送健康数据。iOS 仅能提前排定部分非系统原生支持的重复提醒，需定期打开 App 补充安排；Android 的通知和准时提醒受系统权限及系统限制影响。'),
 'zh-Hant': (
  '記錄提醒與通知',
  '為每個指標設定多筆本機記錄提醒，支援單次及自訂按日、週、月重複；點選通知開啟對應指標的記錄入口。可隨時暫停、啟用、編輯或刪除，不需要連網。',
  '在指標詳細資料中新增提醒，設定日期與時間，選擇單次、每天或每 N 天、每週或每 N 週（選星期）、每月或每 N 月（選日期），重複提醒還可設定結束日期。可啟停、編輯或刪除每筆提醒，點選通知進入對應指標的記錄入口。提醒在裝置上排定，不傳送健康資料。iOS 僅能事先排定部分非系統原生支援的重複提醒，需定期開啟 App 補充排程；Android 的通知與準時提醒受系統權限及系統限制影響。'),
 'en': (
  'Recording reminders and notifications',
  'Set multiple local reminders per metric, with one-time or custom daily, weekly and monthly schedules. Tap a notification to open the metric’s recording entry point. Pause, enable, edit or delete reminders; no internet connection is required.',
  'Add a reminder in a metric’s details, choose a date and time, and select once, every day or every N days, every week or every N weeks (choose weekdays), or every month or every N months (choose a day of the month). Repeating reminders can have an optional end date. Enable, pause, edit or delete each reminder; tapping its notification opens the metric’s recording entry point. Reminders are scheduled on the device without sending health data. iOS can only schedule a limited number of upcoming notifications for schedules not supported natively; open the app periodically to replenish them. On Android, delivery and exact timing depend on notification and exact-alarm permissions and system restrictions.'),
 'ja': (
  '記録リマインダーと通知',
  '項目ごとに複数のローカルリマインダーを設定できます。単発、日・週・月ごとの繰り返しに対応し、通知をタップすると対象項目の記録画面を開けます。停止・再開・編集・削除が可能で、ネット接続は不要です。',
  '項目の詳細画面でリマインダーを追加し、日時を設定します。単発、毎日または N 日ごと、毎週または N 週ごと（曜日を選択）、毎月または N か月ごと（日付を選択）に対応し、繰り返しの終了日も設定できます。個別に停止・再開・編集・削除でき、通知をタップすると対象項目の記録画面を開きます。通知は端末内で予約され、健康データは送信しません。iOS でシステムが直接対応しない繰り返しは事前に予約できる件数が限られるため、定期的にアプリを開いて追加予約してください。Android では通知と正確な時刻の配信が権限やシステム制限に左右されます。'),
 'ko': (
  '기록 알림 및 리마인더',
  '지표마다 여러 로컬 기록 알림을 설정하고 일회성 또는 일·주·월 단위 반복을 지정하세요. 알림을 탭하면 해당 지표의 기록 화면을 열 수 있습니다. 알림을 중지·활성화·편집·삭제할 수 있으며 인터넷 연결이 필요하지 않습니다.',
  '지표 상세 화면에서 알림을 추가하고 날짜와 시간을 지정하세요. 일회성, 매일 또는 N일마다, 매주 또는 N주마다(요일 선택), 매월 또는 N개월마다(날짜 선택) 반복할 수 있으며 반복 종료 날짜도 선택할 수 있습니다. 개별 알림을 활성화·중지·편집·삭제하고 알림을 탭해 해당 기록 화면을 엽니다. 알림은 기기에서 예약하며 건강 데이터를 전송하지 않습니다. iOS에서 시스템이 직접 지원하지 않는 반복은 미리 예약할 수 있는 알림 수가 제한되므로 주기적으로 앱을 열어 추가 예약하세요. Android 알림 및 정확한 시간에 전달되는지는 알림·정확한 알람 권한과 시스템 제한에 따라 달라집니다.'),
 'de': (
  'Erinnerungen und Benachrichtigungen',
  'Lege mehrere lokale Erinnerungstermine pro Messgröße fest, einmalig oder mit eigenen täglichen, wöchentlichen und monatlichen Wiederholungen. Tippe auf die Benachrichtigung, um die Aufzeichnung zu öffnen. Erinnerungen lassen sich pausieren, aktivieren, bearbeiten oder löschen, ohne Internetverbindung.',
  'Füge in der Detailansicht einer Messgröße eine Erinnerung mit Datum und Uhrzeit hinzu: einmalig, täglich oder alle N Tage, wöchentlich oder alle N Wochen (Wochentage auswählen), monatlich oder alle N Monate (Monatstag auswählen). Wiederholungen können ein optionales Enddatum haben. Aktiviere, pausiere, bearbeite oder lösche jede Erinnerung einzeln; ein Tippen auf die Benachrichtigung öffnet die Aufzeichnung der Messgröße. Die Planung erfolgt lokal, ohne Gesundheitsdaten zu übertragen. iOS kann bei nicht nativ unterstützten Wiederholungen nur begrenzt viele künftige Benachrichtigungen planen; öffne die App regelmäßig, um weitere zu planen. Unter Android hängen Zustellung und genaue Uhrzeit von Benachrichtigungs- und Alarmberechtigungen sowie Systembeschränkungen ab.'),
}
for _locale, (_title, _feature, _guide) in REMINDERS.items():
    L[_locale]['features'].append((_title, _feature))
    L[_locale]['guide'].append((_title, _guide))

# Policy covers the unchanged currently distributed 1.0 APK and the newer store
# submission. Existing system/structured entries remain read-only; new writes
# occur only through an explicitly confirmed supported new-record action.
from submission_health_policy import HEALTH_POLICY
for _locale, _policy in HEALTH_POLICY.items():
    if _locale not in L: continue
    _content=L[_locale]
    for _i,_key in ((0,'scope'),(3,'system'),(6,'delete')):
        _content['privacy'][_i]=(_content['privacy'][_i][0],_policy[_key])
    _content['guide'].append((_policy['guide_title'],_policy['guide']))
    _content['faq'].append((_policy['guide_title'],_policy['guide']))

from additional_locale_content import ADDITIONAL
for language, data in ADDITIONAL.items():
    L[language] = data["L"]
    DESKTOP[language] = data["DESKTOP"]
    REMINDERS[language] = data["REMINDERS"]
