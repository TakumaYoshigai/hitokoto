# ヒトコト（Hitokoto） ― 情報過多を削ぎ落とす、たった1行の引き算AI

複雑な役所通知・病院の予約票・怪しいDMなどの情報過多な書類から、高齢者やデジタル疲れを抱える人向けに **「絵文字1個＋20文字以内のたった1行」** だけを抽出し、離れて暮らす家族と Google ドライブ経由で安全に見守り連携できる **Gemini Skills パッケージ** です。

専用アプリのインストールやサーバー構築は不要で、いつもの **Gemini** と **Google ドライブ** だけで今日から使えます。

> **Web配布・体験ページ**：[https://takumayoshigai.github.io/hitokoto/](https://takumayoshigai.github.io/hitokoto/) ｜ **対応環境**：Gemini（無料版・有料版） / Google ドライブ ｜ **ライセンス**：[MIT](LICENSE)

---

## 🔍 ビフォー／アフター（通常のAIとの違い）

通常のAIが「親切にすべてを説明しようとする（足し算）」のに対し、ヒトコトは**「迷わせない1行だけを返す（引き算）」**ことと、**「判断に迷う背景不足は裏側で家族へ繋ぐ」**ことに徹しています。

| 書類の例 | 通常のAI（足し算） | ヒトコト `/hitokoto`（引き算） | 裏側の見守り動作 |
| :--- | :--- | :--- | :--- |
| **役所の健診・納付通知**<br>（約800字・条例・3コース表・免除条件※1〜※6） | 長文の制度解説・コース比較・免除要件の箇条書きがズラッと返る | `💰 12/25までに3千円振込`<br>（※背景未確認時は判断保留） | 共有フォルダ直下へ静かに `【ログ】` を記録（本人画面に通知なし） |
| **怪しい高額勧誘DM**<br>（赤帯の煽り・極小文字に月額12,800円×6回の定期購入罠） | 注意喚起と契約条件の解説が長文で返り、かえって判断に疲れる | `🗑️ 電話せずゴミ箱へ・家族共有済` | 家族向けに罠の詳細をまとめた `【要確認】` メモを起票 |
| **病院の外来予約票**<br>（専門薬剤名・絶食注意・駐車場・精算機手順） | 検査前の食事・服薬分岐や院内手順の長い説明が並ぶ | 初回：`✋ 触らず家族へ連絡・メモ共有済`<br>回答後：`🏥 火曜10時 保険証もつ` | 「確認したい1問」付き `【要確認】` 起票 → 家族の回答でプロフィール自動育成 |

---

## ✨ 主な特徴

* **極限の引き算（20文字1行）**
  * 前置き・長文解説・複数の選択肢をすべて禁止し、「`💰 12/25までに3千円振込`」「`🗑️ 広告です。ゴミ箱へ`」のように迷わず即断できる1行だけを返します。
* **背景不足は独断せず判断保留**
  * 服薬状況（糖尿病薬・抗凝固薬など）や契約有無、免除区分が書類だけで分からない場合は、AIが推測せず **`✋ 触らず家族へ連絡・メモ共有済`** と安全に保留し、家族へ「確認したい1問」付きの相談メモを作成します。
* **親子2スキル連携 ＆ 複数人対応**
  * 親側スキル `hitokoto` と家族側スキル `hitokoto-family` が、共有フォルダ **`ヒトコト_家族共有_[呼び名]`** を挟んで連携します。家族がチャットで1問答えるだけで共有の **`家族プロフィール`** が自動で育ち、複数人（母・父・義父母など）を見守る場合の取り違え防止ガードも備えています。
* **全件見守りログ ＆ 機微情報マスク**
  * 判読できた日常書類も `【ログ】` として共有フォルダ直下へ静かに記録し、誤判定を防ぐ安全網として機能します（本人チャットにはログ通知を出さず1行だけを維持）。マイナンバー・暗証番号・生年月日は保存せず、口座番号・カード番号・個人の電話番号等は末尾4桁以外を `****` で伏せ字にします。なお、原本の写真ファイル自体はドライブへ保存せず、機微情報を伏せ字にしたテキスト要約のみを記録します（重要な書類は紙のまま保管してください）。

---

## 🔄 全体のしくみ

```mermaid
flowchart TD
    P["親側 /hitokoto（書類写真・PDFを送信）"] --> Check{"書類の判定と背景照合"}
    Check -->|"低リスク・背景確認済（通常モード）"| Out1["本人画面：💰 12/25までに3千円振込（1行のみ）"]
    Check -->|"背景不明・詐欺・高額・期限切れ（家族相談モード）"| Out2["本人画面：✋ 触らず家族へ連絡・メモ共有済"]

    subgraph Drive["Google ドライブ「ヒトコト_家族共有_[呼び名]」"]
        Prof["直下：家族プロフィール_[呼び名]"]
        Logs["直下：YYYY-MM-DD_【要確認】および【ログ】"]
    end

    Out1 -->|"裏側で静かに記録"| Logs
    Out2 -->|"確認1問付きメモ起票"| Logs

    Logs -->|"2段構え検索で横断把握"| Fam["家族側 /hitokoto-family（チャットで1問回答：「母は糖尿病の薬は飲んでないよ」）"]
    Fam -->|"① 確認済を追記"| Logs
    Fam -->|"② 自動育成（次回から親側AIが即断）"| Prof
    Fam -->|"③ 親へ送れる確定1行を生成"| Final["LINE等で送信：🏥 火曜10時 保険証もつ"]
```

---

## 🛡️ 安全設計とガード機構

| ガード機構 | 設計内容 |
| :--- | :--- |
| **20文字1行の出力強制** | 絵文字1個＋半角スペース＋本文20文字以内を厳守し、前置き・挨拶・リンク・ファイルチップを排除 |
| **背景不足・期限切れの判断保留** | 服薬有無・免除区分・契約状況が未確認、または期限切れの書類は推測せず家族相談モードへ切り替え |
| **全件見守り・監査ログ** | 判読できた通常書類も `【ログ】` として共有フォルダ直下へ静かに保存し、家族側からの事後監査を可能に |
| **複数人・複数案件の取り違え防止** | 対象者や未対応案件が一意特定できない家族からの回答は推測更新せず、必ず1行で確認してから反映 |
| **機微情報の記録禁止＆部分マスク** | マイナンバー・暗証番号・パスワード・生年月日は一切保存せず、口座番号・カード番号等は末尾4桁以外を `****` 化 |
| **ツール未接続時の安全フォールバック** | Google ドライブ未連携やエラー発生時もエラー長文や謝罪を出さず、規定の1行案内へ安全にフォールバック |

---

## 🚀 クイックスタート（所要約5分・4ステップ）

1. **スキルを Gemini へ登録する**
   * [GitHub Releases](https://github.com/TakumaYoshigai/hitokoto/releases/latest) から親側 [hitokoto.zip](https://github.com/TakumaYoshigai/hitokoto/releases/latest/download/hitokoto.zip) と家族側 [hitokoto-family.zip](https://github.com/TakumaYoshigai/hitokoto/releases/latest/download/hitokoto-family.zip) をダウンロードし、[docs/gemini_skill_guide.md](docs/gemini_skill_guide.md) の手順に従って Gemini の「カスタマイズ ＞ スキル」へアップロードします。
   * スマホしかない場合は、ブラウザで `gemini.google.com` を「PC版サイト」表示にして登録できます（[導入ガイド](docs/gemini_skill_guide.md) の「方法C」参照）。
   * **Google ドライブ連携をオンにする**：親側・家族側の両方の Gemini で「設定 ＞ アプリ」（表示名は環境により異なります）から Google Workspace（Google ドライブ）連携と「Gemini アプリ アクティビティ」をオンにします（オフのままだと1行判定のみで、ドライブへの記録や家族連携は動きません）。
2. **親側で共有フォルダを手動作成して共有し、初期設定を実行する**
   * 親側の Google ドライブで **`ヒトコト_家族共有_母`**（1人運用なら `ヒトコト_家族共有`）フォルダを手動で作成し、家族の Gmail アドレスを指定して **「編集者」権限** で共有します。
   * 親側の Gemini チャットで **`/hitokoto 初期設定 母`**（1人運用なら `そのまま`）を実行すると、フォルダ直下に `家族プロフィール_母` が自動生成されます。
3. **家族側でショートカット追加 ＆ 接続テスト**
   * 家族側の Google ドライブ「共有アイテム」から親フォルダを1度開き、**「整理 ＞ ショートカットを追加」** でマイドライブへ配置します。
   * 家族側の Gemini チャットで **`/hitokoto-family 接続テスト`** を実行し、`✅ 接続OK` を確認します。
4. **サンプルテキストで動作確認する**
   * `samples/` 配下の架空テキストサンプル（[役所通知](samples/sample_01_city_notice.txt)・[怪しいDM](samples/sample_02_scam_dm.txt)・[病院の予約票](samples/sample_03_hospital_slip.txt)・[家族背景メモ](samples/sample_04_family_memo.txt)）をコピーしてチャットへ貼るだけで、`/hitokoto` と `/hitokoto-family` の動作をすぐ試せます（[Web配布・体験ページ](https://takumayoshigai.github.io/hitokoto/) からも確認できます）。

> **動作環境について**：無料版・有料版いずれの Gemini でも利用でき、Google Workspace 連携がオフの環境でも単体の1行判定（安全フォールバック）として動作します（詳細は [導入・活用ガイド](docs/gemini_skill_guide.md) を参照）。

---

## 💡 活用シーンの広がり

* **離れて暮らす親・複数人の遠距離見守り**：母・父・義父母など複数の家族を1つのチャットから横断把握し、取り違えなく見守れます。
* **スマホ操作が難しい高齢者へのやさしい運用**：親御さんはスマホの Gemini アプリで書類の写真を撮って送るだけ。家族側からフォルダを先に作成して共有する逆共有や、チャット内で親子2層表示できる家族レポート併用モードにも対応しています。
* **デジタル疲れ・書類整理の負担軽減**：高齢者だけでなく、複雑な通知やDMの仕分けに疲れた方自身の日常フィルターとして使えます。
* **地域サポート・家族間での手軽な展開**：専用開発なしで ZIP パッケージをインポートするだけで、同じ仕組みを他の家庭にもそのまま渡せます。

---

## 📁 収録ファイル一覧

* [README.md](README.md) ― 本ドキュメント
* [index.html](index.html) ― GitHub Pages 用 紹介・ZIP配布・ビジュアル導入ガイド
* `assets/` ― GitHub Pages 用の説明イラスト一式（`.jpg`）
* [LICENSE](LICENSE) ― MIT ライセンス全文
* [docs/gemini_skill_guide.md](docs/gemini_skill_guide.md) ― スキルの導入手順 ＆ 2スキル連携・運用ガイド
* [GitHub Releases（配布用 ZIP）](https://github.com/TakumaYoshigai/hitokoto/releases/latest) ― `hitokoto.zip` / `hitokoto-family.zip` を自動ビルド・配布（ローカル生成時は `build_and_verify.py` / `.ps1` を使用）
* [skills/hitokoto/SKILL.md](skills/hitokoto/SKILL.md) ― 親側『ヒトコト』スキル本体定義（20文字以内ルール＋日付付き `【ログ】`/`【要確認】` 記録＋セットアップモード）
* [skills/hitokoto/references/scam_and_noise_checklist.md](skills/hitokoto/references/scam_and_noise_checklist.md) ― スキル同梱の詐欺DM・判断保留・視覚ノイズ判定チェックリスト
* [skills/hitokoto/references/family_context_template.md](skills/hitokoto/references/family_context_template.md) ― 家族プロフィール（背景メモ）テンプレート
* [skills/hitokoto-family/SKILL.md](skills/hitokoto-family/SKILL.md) ― 家族側『ヒトコト・ファミリー』スキル本体定義（複数人横断要約＋取り違え防止ガード＋プロフィール自動育成＋接続テスト）
* [skills/hitokoto-family/references/family_context_template.md](skills/hitokoto-family/references/family_context_template.md) ― 家族側スキル同梱の家族プロフィールテンプレート
* [samples/sample_01_city_notice.txt](samples/sample_01_city_notice.txt) ― 架空の自治体 健診・振込通知（テキスト）
* [samples/sample_02_scam_dm.txt](samples/sample_02_scam_dm.txt) ― 架空の怪しい高額勧誘DM（テキスト）
* [samples/sample_03_hospital_slip.txt](samples/sample_03_hospital_slip.txt) ― 架空の病院 外来予約票・注意書き（テキスト）
* [samples/sample_04_family_memo.txt](samples/sample_04_family_memo.txt) ― `/hitokoto-family` 初期テスト用の架空の家族・ケアマネジャー背景メモ
* [AGENTS.md](AGENTS.md) ― Antigravity 向けリポジトリ開発ルール
* `.github/workflows/` ― CI 整合性検証・タグ連動の自動リリースワークフロー
* `.agents/` ― Antigravity 向け開発補助設定（詳細ルール・ZIP 生成検証スキル・QA/レビュー用サブエージェント）

---

## ⚖️ 免責事項 ＆ ライセンス

* 本スキルは書類の内容整理および家族間の見守り補助を目的としたものであり、医療・服薬・行政手続き・金銭・法務に関する最終判断は、必ずご本人・ご家族および医療機関・自治体等の公式窓口へご確認ください。
* 本リポジトリに含まれるサンプル書類内の自治体名・医療機関名・事業者名・氏名・住所・電話番号・口座番号はすべて動作確認用の架空データです。
* 本プロジェクトは [MIT License](LICENSE) のもとで公開されています。
