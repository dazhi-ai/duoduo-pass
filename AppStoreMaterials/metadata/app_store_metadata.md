# 多多密码管理器 / DuoDuo Pass — 6 国 App Store 提审文案与配置包

> 覆盖目标市场：**中国大陆 (`zh-Hans`)、美国 (`en-US`)、英国 (`en-GB`)、法国 (`fr-FR`)、日本 (`ja`)、韩国 (`ko`)**
> 两大核心宣传卖点已前置突出：
> 1. **全平台账号密码痛点**：平台账号太多不好管、密码设简单易被破解、设复杂又记不住 → 一键生成复杂强密码 + 两地分离安全留档（本机发信即删、邮箱不含账号）。
> 2. **家长临时授权与收回设备锁屏密码**：家长仅在学习等必要时把锁屏密码告知少年儿童使用，用完收回手机/平板后即可安全更换新密码并邮件留档，家长不怕记混。

---

## 一、通用后台配置（App Store Connect）

| 配置项 | 推荐填写值 |
| :--- | :--- |
| **Bundle ID** | `com.wz.LockPassManager` |
| **App ID** | `6853545919` |
| **主类别（Primary Category）** | `工具`（Utilities） |
| **次类别（Secondary Category）** | `效率`（Productivity） |
| **年龄分级（Age Rating）** | **4+**（全部内容分级项选“无”） |
| **版权（Copyright）** | `© 2026 DuoDuo Pass` |
| **定价与销售范围** | **中国大陆：免费（¥0）**<br>**美国：\$0.99**；**英国 / 法国 / 日本 / 韩国**：按 \$0.99 基准价由 App Store 自动换算当地货币（£0.99 / €0.99 / ¥150–160 / ₩1,500） |
| **App 隐私（App Privacy）** | 选 **「否，我们不从此 App 收集数据」**（与包内 `PrivacyInfo.xcprivacy` 完全一致） |
| **出口合规（Export Compliance）** | 已在 `Info.plist` 内置 `ITSAppUsesNonExemptEncryption = false`，自动免审 |
| **技术支持邮箱** | `328087666@qq.com` |
| **隐私政策网址 / 技术支持网址** | 将 `AppStoreMaterials/web/index.html` 托管至 GitHub Pages / Cloudflare Pages 后填入（`https://<你的域名>/#privacy` 与 `https://<你的域名>/#support`） |

### App 审核备注（App Review Notes — 英文版）

```text
DuoDuo Pass is a 100% local, offline iOS/iPadOS utility with zero backend servers and no user login accounts required.

How to review:
1. On first launch, enter any 6-digit numeric code twice (e.g., 258369) to initialize your baseline passcode & App PIN.
2. No test account or login credentials are needed.
3. Optional email backup uses Apple's native MFMailComposeViewController via the device's built-in iCloud Mail (never asks for email credentials). If testing on a device without Mail configured, the built-in Share/Copy fallback and iCloud Mail setup guide can be tested directly.
4. All local features (strong password generator, split-storage account vault, device passcode rotation wizard, local reminders, offline privacy policy, and zero-network privacy proof) work completely offline, including in Airplane Mode.
```

---

## 二、6 个国家 / 地区本地化商店文案

### 1. 中国大陆 — 简体中文（`zh-Hans`）
- **App 名称**：`多多密码管理器`
- **副标题（≤30 字）**：`纯本地账号密码本与家长锁屏换密`
- **宣传文本（≤170 字）**：`全平台账号太多记不住、简单密码易被破解？一键生成复杂强密码并两地分离存邮箱，发信即删双向防泄露；家长必要时将手机/iPad 告知孩子使用，收回即可安全换锁屏密码不怕忘。100% 纯本地零联网。`
- **关键词（≤100 字符）**：`密码管理,账号密码本,密码生成器,锁屏密码,家长控制,iPad密码,离线密码,两地分离,隐私保护,防沉迷`
- **应用描述**：
```text
生活中是否常遇到这两大密码难题？
1. 各个平台的账号密码越来越多，管理起来费心又容易忘——设得太简单担心被破解，设得太复杂自己又根本记不住。
2. 家里少年儿童在学习等必要时刻需要使用手机或 iPad，家长不得不临时告知锁屏密码；收回设备后想立刻更换密码防止孩子无节制使用，却又担心频繁换密把自己锁在门外。

「多多密码管理器」是一款 100% 纯本地、零服务器、不联网的密码管理工具，一站式解决这两大核心痛点：

【核心功能一：全平台账号密码管理（强密码 + 两地分离防泄露）】
• 复杂密码一键生成直用：支持 8/12/16 位大小写字母、数字与特殊符号组合，建号或改密时一键生成并复制，彻底告别“弱密码怕被破、强密码记不住”。
• 唯一 ID 两地分离架构：每条登记自动生成唯一 ID（如 PW-8K4M9P）。发往自己邮箱的邮件仅包含「记录 ID + 平台 + 密码」（绝不含登录账号）；邮件发出后，本机钥匙串密码立即永久销毁，只留「记录 ID + 平台 + 脱敏账号」。
• 双向防攻破 + 秒速找回：即使邮箱泄露，没有账号无法登录；即使手机丢失或被翻看，本机根本没有密码。需要时本机看脱敏账号、一键复制 ID 去邮箱一搜即得。

【核心功能二：家长锁屏密码临时授权与收回换密】
• 用后收回及时提醒：支持按设备设定 7/14/30 天定期换密提醒；仅在必要时将密码告知孩子使用，收回手机或平板后点一下「刚给孩子用过」，即可预约今晚本地提醒换密。
• 三步防出错换密向导：自动生成避开连号、重复与历史记录的新密码，同屏超大字号对照显示旧密码与新密码；在系统改好回 App 确认后才更新记录，避免改到一半记混。
• 仅发最新密码到家长邮箱：调用本机免费 iCloud 邮箱发信（绝不索要邮箱密码），可发往最多 2 个家长邮箱，正文只含最新密码，随时在邮箱搜设备名一秒查回。

【100% 纯本地 · 零联网亲手可验】
• 零开发者服务器、零第三方 SDK、零广告追踪，内置离线隐私政策与零联网自证页。
• 开启「飞行模式」全本地功能照常可用，亦可在 iPhone「设置 → 隐私与安全性 → App 隐私报告」核查本 App 联网域名 = 0。
• 面容/触控 ID 与独立 6 位应用密码双重守护（绝不回退设备锁屏密码），切后台自动模糊上锁，复制密码仅限本机生效并自动清空剪贴板。
```

---

### 2. 美国 — English (U.S.) (`en-US`)
- **App Name**: `DuoDuo Pass`
- **Subtitle (≤30 chars)**: `Offline Vault & Kids Passcodes`
- **Promotional Text (≤170 chars)**: `Too many accounts to remember? Generate strong passwords & store them split between phone and inbox. Plus easy iPhone/iPad passcode rotation after kids borrow your device.`
- **Keywords (≤100 chars)**: `password manager,password generator,offline vault,passcode,parental control,kids ipad,privacy`
- **Description**:
```text
Solve two everyday password headaches with one 100% local, zero-server app:

1. Too many online accounts, impossible to manage: Simple passwords get hacked, while strong complex passwords are hard to remember.
2. Sharing devices with kids only when necessary: When children need your iPhone or iPad for homework, you have to share the passcode—and once you take the device back, rotating the passcode regularly keeps screen time under control without risking locking yourself out.

DuoDuo Pass handles both securely, completely offline:

[1. All-Platform Password Vault — Strong Passwords & Split-Storage]
• Generate & Copy Complex Passwords: Create strong 8/12/16-character passwords with symbols and copy them straight into sign-ups—no more weak reused passwords or forgotten logins.
• True Two-Way Split-Storage: Each entry receives a unique Record ID (e.g., PW-8K4M9P). Your backup email contains ONLY Record ID, Platform, and Password (never your login username). Immediately after sending, the local password is permanently deleted from Keychain, leaving only ID, Platform, and masked username on your phone.
• Safe From Both Sides: A leaked inbox has no username; a lost phone has no password. Retrieve any password in 2 seconds by copying the Record ID into your mail search.

[2. Parent Passcode Rotation — Grant Temporarily, Reclaim Securely]
• Reclaim & Rotate Reminders: Share your passcode only when your child genuinely needs the iPhone or iPad, then tap "Kid Used It" when taking it back to schedule an offline reminder—or set 7/14/30-day schedules per device.
• 3-Step Mistake-Free Rotation: Generates codes avoiding sequences, repeats, and your last 10 passcodes, displaying old and new codes side-by-side in extra-large digits until you confirm the update in Settings.
• Latest-Only Email Backup: Sends ONLY the newest passcode via your device's built-in free iCloud Mail (never asks for email passwords) to 1–2 parent inboxes.

[100% Offline · Verifiable Zero Networking]
• Zero developer servers, zero third-party SDKs, zero tracking.
• Verify yourself in Airplane Mode or via iOS Settings → Privacy & Security → App Privacy Report (0 network domains).
• Protected by Face ID / Touch ID or a dedicated 6-digit App PIN (never falls back to your device passcode), automatic background blur/lock, and local-only auto-clearing clipboard.
```

---

### 3. 英国 — English (U.K.) (`en-GB`)
- **App Name**: `DuoDuo Pass`
- **Subtitle (≤30 chars)**: `Offline Vault & Kids Passcodes`
- **Promotional Text (≤170 chars)**: `Too many accounts to remember? Generate strong passwords & store them split between phone and inbox. Plus easy iPhone/iPad passcode rotation after kids borrow your device.`
- **Keywords (≤100 chars)**: `password manager,password generator,offline vault,passcode,parental control,kids ipad,privacy`
- **Description**：同 `en-US`（自然通用英语，清晰覆盖两大核心卖点）。

---

### 4. 法国 — Français (`fr-FR`)
- **Nom de l'app**: `DuoDuo Pass`
- **Sous-titre (≤30 car.)**: `Mots de passe & codes famille`
- **Texte promotionnel (≤170 car.)**: `Trop de comptes à retenir ? Créez des mots de passe forts séparés entre téléphone et e-mail. Et changez facilement le code iPhone/iPad après l'usage nécessaire des enfants.`
- **Mots-clés (≤100 car.)**: `mot de passe,generateur,coffre hors ligne,code acces,controle parental,ipad enfant,confidentialite`
- **Description**:
```text
DuoDuo Pass résout deux défis quotidiens dans une app 100 % locale et sans serveur :

1. Trop de comptes en ligne difficiles à gérer : les mots de passe simples sont faciles à pirater, mais les mots de passe complexes sont impossibles à retenir.
2. Prêt ponctuel de l'iPhone ou de l'iPad aux enfants : lorsque vous devez communiquer le code pour les devoirs, changez-le facilement dès que vous récupérez l'appareil — sans jamais risquer d'oublier votre nouveau code.

[1. Comptes multi-plateformes — Mots de passe forts & stockage séparé]
• Générez et copiez des mots de passe robustes (8/12/16 car. avec symboles) dès l'inscription.
• Double protection : Chaque fiche reçoit un ID unique (ex. PW-8K4M9P). L'e-mail contient uniquement ID, plateforme et mot de passe (jamais votre identifiant). Dès l'envoi, le mot de passe est définitivement supprimé de l'appareil.
• Retrouvez un mot de passe en 2 secondes en cherchant l'ID dans votre boîte mail.

[2. Codes d'accès famille — Prêt temporaire & reprise de contrôle]
• Rappels locaux : Planifiez tous les 7, 14 ou 30 jours ou appuyez sur « Enfant l'a utilisé » en récupérant la tablette pour programmer un rappel dès ce soir.
• Changement guidé en 3 étapes : Évite les suites et les 10 derniers codes ; affiche l'ancien et le nouveau code côte à côte en grands caractères avant confirmation.
• Sauvegarde du dernier code uniquement via votre Mail iCloud gratuit (aucun mot de passe e-mail demandé) vers 1 ou 2 boîtes.

[100 % local · Zéro réseau vérifiable]
• Zéro serveur, zéro SDK tiers, zéro publicité. Vérifiable en Mode Avion et dans le Rapport de confidentialité des apps (0 domaine réseau).
• Face ID / Touch ID ou PIN dédié à 6 chiffres (jamais le code de l'appareil), floutage automatique et presse-papiers local à effacement automatique.
```

---

### 5. 日本 — 日本語 (`ja`)
- **App 名**: `DuoDuo Pass`
- **サブタイトル（≤30 文字）**: `強力パスワード分離保管＆親子パスコード`
- **プロモーション用テキスト（≤170 文字）**: `増え続けるアカウント管理に：簡単なパスワードは危険、複雑だと忘れる悩みを分離保管で解決。学習など必要な時だけお子様に端末を貸し、回収後に安全にパスコード更新＆メール控え。100%オフライン。`
- **キーワード（≤100 文字）**: `パスワード管理,パスワード生成,パスコード,オフライン,ペアレンタルコントロール,iPad,子供,プライバシー,分離保管`
- **概要**:
```text
日々の2つのパスワードの悩みを、100%ローカル・通信ゼロの1つのアプリで解決します。

1. 増え続ける各種サービスのアカウント管理：簡単なパスワードは不正アクセスが心配、かといって複雑なパスワードは覚えきれない。
2. お子様への一時的な端末貸し出しと回収後の管理：学習など必要な時だけiPhone・iPadのパスコードを教えて使わせ、回収した後にすぐ新しいパスコードへ安全に変更して、自分のメールに最新だけ控えたい。

【特長1：全サービス対応アカウント管理（強力生成＆分離保管）】
• 強力パスワードをワンタップ生成＆コピー：8・12・16文字の英数字＋記号パスワードを即作成してそのまま新規登録・変更に利用可能。
• 固有IDによる両面分離保管：各項目に固有ID（例：PW-8K4M9P）を発行。メールにはID・サービス名・パスワードのみ送信（ログインIDは一切記載せず）、送信直後に端末からパスワードを永久削除します。
• 漏洩リスクを両面から遮断：メールが漏れてもID不明でログイン不可、端末を失くしてもパスワード残存ゼロ。ID検索で2秒で取り出せます。

【特長2：端末パスコードの一時共有＆回収後の安全更新】
• 回収後リマインダー：7・14・30日周期の定期通知に加え、必要な時だけお子様に貸して回収したら「子供が使った」をタップして今夜の変更リマインドを予約。
• ミスを防ぐ3ステップ変更：連番・重複・直近10回を除外して生成し、旧新パスコードを大きく並べて確認。設定で変更完了するまで旧記録は上書きされません。
• 最新パスコードのみメール控え：標準の無料iCloudメールで1〜2件の宛先へ自動作成（メールのパスワード入力不要）。

【100%オフライン・通信ゼロを自分で検証】
• 開発者サーバー0・外部SDK 0・広告トラッカー0。機内モードでも全ローカル機能が動作し、iOS「Appプライバシーレポート」で通信ドメイン0を確認可能。
• Face ID / Touch ID または6桁アプリ専用PIN（端末パスコードへの代替無効）、自動ぼかし＆ロック、端末限定クリップボード自動消去を搭載。
```

---

### 6. 韩国 — 한국어 (`ko`)
- **앱 이름**: `DuoDuo Pass`
- **부제 (≤30자)**: `강력 암호 분리보관 & 자녀 기기 잠금관리`
- **프로모션 텍스트 (≤170자)**: `수많은 플랫폼 계정, 쉬운 암호는 불안하고 복잡한 암호는 기억하기 힘드신가요? 강력 암호 생성·이중 분리 보관과, 자녀에게 필요할 때만 기기를 빌려준 뒤 회수 후 안전하게 잠금 암호를 바꾸는 100% 오프라인 도구.`
- **키워드 (≤100자)**: `비밀번호관리,암호생성기,잠금비밀번호,오프라인,자녀보호,아이패드,스크린타임,개인정보보호,분리보관`
- **설명**:
```text
일상 속 두 가지 비밀번호 고민을 100% 로컬·오프라인 앱 하나로 해결하세요.

1. 너무 많은 플랫폼 계정과 비밀번호: 단순하게 설정하면 해킹이 걱정되고, 복잡하게 만들면 정작 본인이 기억하지 못해 관리가 어렵습니다.
2. 자녀에게 꼭 필요할 때만 기기를 허용하고 회수 후 암호 교체: 학습 등 필요한 순간에만 iPhone·iPad 잠금 비밀번호를 알려주어 사용하게 하고, 기기를 회수한 뒤 새 비밀번호로 안전하게 변경해 부모님만 메일로 보관할 수 있습니다.

[핵심 기능 1: 전체 플랫폼 계정 관리 (강력 생성 + 이중 분리 보관)]
• 복잡한 비밀번호 원탭 생성 및 복사: 8·12·16자리 영문·숫자·특수문자 조합을 바로 생성·복사해 신규 가입이나 변경에 즉시 사용하세요.
• 고유 ID 이중 분리 보안: 항목마다 고유 ID(예: PW-8K4M9P)가 부여됩니다. 메일에는 ID·플랫폼·비밀번호만 발송되며(로그인 계정 미포함), 발송 즉시 기기 키체인에서 비밀번호가 영구 삭제됩니다.
• 양방향 유출 차단 & 2초 조회: 메일이 유출돼도 계정을 알 수 없고, 휴대폰을 잃어버려도 기기에 암호가 남지 않습니다. 고유 ID 복사 후 메일 검색으로 2초 만에 확인하세요.

[핵심 기능 2: 자녀 임시 허용 및 회수 후 잠금 비밀번호 변경]
• 회수 후 변경 알림: 기기별 7·14·30일 정기 알림은 물론, 자녀가 필요한 작업을 마치고 기기를 회수한 뒤 '자녀가 방금 사용'을 눌러 오늘 밤 변경 알림을 바로 예약하세요.
• 실수 없는 3단계 변경: 쉬운 패턴과 최근 10회 이력을 제외하고 기존·새 암호를 큰 글씨로 나란히 대조합니다. 시스템 변경을 확정하기 전까지 기존 암호는 그대로 유지됩니다.
• 최신 암호만 부모 메일로 백업: 기기의 무료 iCloud 메일(이메일 비밀번호 불필요)로 지정한 1~2개 메일에 최신 암호만 발송합니다.

[100% 순수 로컬 · 무통신 직접 검증]
• 개발자 서버 0 · 서드파티 SDK 0 · 광고/추적 0. 에어플레인 모드 및 iOS '앱 개인정보 보호 리포트'에서 네트워크 도메인 0을 직접 확인할 수 있습니다.
• Face ID / Touch ID 및 6자리 앱 전용 PIN(기기 잠금 암호 대체 차단), 자동 블러 잠금, 기기 전용 클립보드 자동 삭제 지원.
```
