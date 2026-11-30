# ヒトコト（Hitokoto） ― 情報過多を削ぎ落とす、たった1行の引き算AI

複雑な役所通知・病院の予約票・怪しいDMなどの情報過多な書類から、高齢者やデジタル疲れを抱える人向けに **「絵文字1個＋20文字以内のたった1行」** だけを抽出し、離れて暮らす家族と安全に見守り連携できる **Gemini Notebook（旧 NotebookLM）用ソースリポジトリ** です。

専用アプリのインストールやサーバー構築、待機時間の長い Google ドライブ連携ツールの都度呼び出しは不要。**このリポジトリのルールページ／ファイルを Gemini Notebook の「ソース」として追加し、カスタム指示を貼るだけ** で今日から使えます。

> **Webガイドページ（GitHub Pages）**：[https://takumayoshigai.github.io/hitokoto/](https://takumayoshigai.github.io/hitokoto/) ｜ **対応環境**：Gemini Notebook（旧 NotebookLM） ｜ **ライセンス**：[MIT](LICENSE)
>
> ※ 従来の「Gemini スキル（ZIP）＋ Google ドライブ自動追記版（v1.5.1）」は、`archive/gemini-skills` ブランチに保管しています。

---

## 🔗 Gemini Notebook へそのまま登録できるソース一覧

Gemini Notebook の「ソースを追加」から、以下の URL またはファイルをそのままソースとして読み込めます。

| 用途 | Gemini Notebook への登録方法（推奨） | リポジトリ内ファイル |
| :--- | :--- | :--- |
| **① ルールブック（必須）** | 「ウェブサイト」に `https://takumayoshigai.github.io/hitokoto/notebook/source.html` を追加（または [hitokoto_rules_source.md](notebook/hitokoto_rules_source.md) をアップロード） | [notebook/source.html](notebook/source.html)<br>[notebook/hitokoto_rules_source.md](notebook/hitokoto_rules_source.md) |
| **② 家族プロフィール（背景）** | [family_profile_template.md](notebook/family_profile_template.md) を記入して「テキストを貼り付け」（または Google ドキュメントとして追加） | [notebook/family_profile_template.md](notebook/family_profile_template.md) |
| **③ チャットカスタム指示** | 右上チャット設定 ＞「会話スタイルを定義 ＞ カスタム」へ全文コピペ | [notebook/chat_custom_instruction.md](notebook/chat_custom_instruction.md) |
| **④ 動作確認用サンプル** | テスト時は [sample_04_family_memo.txt](samples/sample_04_family_memo.txt) 等をソース追加 | [samples/](samples/) |

* GitHub Raw URL で取得する場合：`https://raw.githubusercontent.com/TakumaYoshigai/hitokoto/main/notebook/hitokoto_rules_source.md`

---

## 🔍 ビフォー／アフター（通常のAIとの違い）

通常のAIが「親切にすべてを説明しようとする（足し算）」のに対し、ヒトコトは**「迷わせない1行だけを返す（引き算）」**ことと、**「判断に迷う背景不足は原本写真ごと家族へ繋ぐ」**ことに徹しています。

| 書類の例 | 通常のAI（足し算） | ヒトコト：親モード（引き算） | 家族側の見守り動作（家族モード） |
| :--- | :--- | :--- | :--- |
| **役所の健診・納付通知**<br>（約1,800字・条例・3コース表・免除条件※1〜※6） | 長文の制度解説・コース比較・免除要件の箇条書きがズラッと返る | `💰 12/25までに3千円振込`<br>（※背景未確認時は判断保留） | `家族：要確認ある？` で `📝 日常書類サマリー` として一覧確認 |
| **怪しい高額勧誘DM**<br>（赤帯の煽り・極小文字に月額12,800円×6回の定期購入罠） | 注意喚起と契約条件の解説が長文で返り、かえって判断に疲れる | `🗑️ 電話せずゴミ箱へ・写真共有済` | `🚨 要確認` に罠の詳細付きで表示（画像原本もノートブック上で確認可） |
| **病院の外来予約票**<br>（専門薬剤名・絶食注意・駐車場・精算機手順） | 検査前の食事・服薬分岐や院内手順の長い説明が並ぶ | 初回：`✋ 触らず家族へ連絡・写真共有済`<br>回答後：`🏥 火曜10時 保険証もつ` | 「確認したい1問」を表示 → 家族の回答から確定1行＋プロフィール追記行を生成 |

---

## ✨ 主な特徴

* **ドライブ接続待ちゼロ・高速＆安定応答**
  * ルールと `家族プロフィール` をノートブックのソースとして常駐させるため、毎回外部の Google ドライブ検索ツールを待つ必要がありません。
* **書類の原本写真・PDFをそのまま家族と共有**
  * 親（または代理の家族）が写真をソースに追加した時点で、編集者共有された家族全員が原本画像と OCR テキストを確認できます。
* **極限の引き算（20文字1行）＆ 判断保留ガード**
  * デフォルト（親モード）では前置き・長文・複数選択肢をすべて禁止し、**`[絵文字1個] [日本語20文字以内の1行]`** のみを返します。服薬状況や免除区分が `家族プロフィール` で未確認の場合は推測せず **`✋ 触らず家族へ連絡・写真共有済`** と安全に保留します。
* **1つのノートブックで親子2モード兼用**
  * 「最新の書類を一言で」→ **親モード（20文字1行）**、`家族：要確認ある？` → **家族モード（要確認ブリーフィング＋確定ヒトコト＋プロフィール追記行生成）** に自動で切り替わります。

---

## 🔄 全体のしくみ

```mermaid
flowchart TD
    S0["初期ソース登録：ルール（source.html / .md）＋ 家族プロフィール"] --> NB["共有 Gemini Notebook（例：ヒトコト_母）"]
    P["親側（または代理家族）：書類写真・PDFをソースに追加"] --> NB
    NB -->|"「最新の書類を一言で」"| Out1{"親モード（ルール＋プロフィール照合）"}
    Out1 -->|"低リスク・背景確認済"| R1["💰 12/25までに3千円振込（20文字1行）"]
    Out1 -->|"背景不明・詐欺・高額・期限切れ"| R2["✋ 触らず家族へ連絡・写真共有済（20文字1行）"]

    NB -->|"「家族：要確認ある？」"| Fam["家族モード（全ソース横断ブリーフィング）"]
    Fam -->|"❓ 確認1問に回答"| Gen["① 親へ送る確定1行生成 ＋ ② プロフィール追記行出力"]
    Gen -->|"メモに保存→ソース変換 / 同期ドキュメント追記"| S0
    Gen -->|"LINE等で送信"| R3["🏥 火曜10時 保険証もつ"]
```

---

## 🚀 クイックスタート（所要約5分・4ステップ）

詳しい手順と検証シナリオは [docs/gemini_notebook_guide.md](docs/gemini_notebook_guide.md) をご覧ください。

1. **ノートブックを作成する**
   * [Gemini Notebook](https://notebook.google/) で見守り対象ごとにノートブックを1つ作成します（例：`ヒトコト_母`）。
2. **ソースを2つ追加する**
   * **ルールソース**：「ソースを追加 ＞ ウェブサイト」で `https://takumayoshigai.github.io/hitokoto/notebook/source.html` を追加します（または [notebook/hitokoto_rules_source.md](notebook/hitokoto_rules_source.md) をアップロード）。
   * **家族プロフィール**：[notebook/family_profile_template.md](notebook/family_profile_template.md) を記入し、「テキストを貼り付け」（または Google ドキュメントとして追加）から登録します（お試し時は [samples/sample_04_family_memo.txt](samples/sample_04_family_memo.txt) でも可）。
3. **「チャットを設定」へカスタム指示を保存する**
   * ノートブック画面右上の調整アイコン ＞「会話スタイルを定義 ＞ カスタム」へ [notebook/chat_custom_instruction.md](notebook/chat_custom_instruction.md) のプロンプト全文を貼り付けて保存します。
4. **家族を「編集者」で共有し、サンプルで動作確認する**
   * 右上の「共有」から家族の Gmail アドレスを **「編集者」** 権限で追加します。
   * [samples/](samples/) 配下の架空サンプル（[役所通知](samples/sample_01_city_notice.txt)・[怪しいDM](samples/sample_02_scam_dm.txt)・[病院の予約票](samples/sample_03_hospital_slip.txt)）をソースに追加し、`最新の書類を一言で` や `家族：要確認ある？` で動作をすぐ試せます。

> **運用上の注意**：Gemini Notebook のチャット履歴はユーザーごとに非共有のため、書類は「ソースを追加」で共有し、マイナンバー・暗証番号・パスワードが写った書類はソースに上げないでください（詳細は [Gemini Notebook 導入ガイド](docs/gemini_notebook_guide.md) 参照）。

---

## 📁 収録ファイル一覧

* [README.md](README.md) ― 本ドキュメント
* [index.html](index.html) ― GitHub Pages 用 紹介・ソースURL案内・ビジュアルガイド
* [docs/gemini_notebook_guide.md](docs/gemini_notebook_guide.md) ― Gemini Notebook 導入・5分検証・運用ガイド
* [notebook/source.html](notebook/source.html) ― Gemini Notebook「ウェブサイト」ソース登録用の軽量 HTML ルールブック
* [notebook/hitokoto_rules_source.md](notebook/hitokoto_rules_source.md) ― Gemini Notebook 用 統合ルールソース（Markdown版）
* [notebook/family_profile_template.md](notebook/family_profile_template.md) ― Gemini Notebook 用 家族プロフィールテンプレート
* [notebook/chat_custom_instruction.md](notebook/chat_custom_instruction.md) ― チャット設定用 カスタム指示プロンプト（親子2モード兼用）
* [samples/sample_01_city_notice.txt](samples/sample_01_city_notice.txt) ― 架空の自治体 健診・振込通知（テキスト）
* [samples/sample_02_scam_dm.txt](samples/sample_02_scam_dm.txt) ― 架空の怪しい高額勧誘DM（テキスト）
* [samples/sample_03_hospital_slip.txt](samples/sample_03_hospital_slip.txt) ― 架空の病院 外来予約票・注意書き（テキスト）
* [samples/sample_04_family_memo.txt](samples/sample_04_family_memo.txt) ― 初期テスト用の架空の家族・ケアマネジャー背景メモ
* [scripts/verify_notebook_sources.py](scripts/verify_notebook_sources.py) ― ソース同期・カスタム指示文字数・リンク切れ・非公開ファイル非リーク検証スクリプト
* `assets/` ― GitHub Pages 用の説明イラスト一式（`.jpg`）
* [AGENTS.md](AGENTS.md) ― Antigravity 向けリポジトリ開発ルール
* `.github/workflows/verify.yml` ― CI 整合性検証ワークフロー

> **旧版（Gemini Skills ＋ Google ドライブ連携）について**：ZIP パッケージ配布および Google ドライブ自動追記版のコード・ガイドは `archive/gemini-skills` ブランチ（タグ `v1.5.1`）に保管しています。

---

## ⚖️ 免責事項 ＆ ライセンス

* 本ツールおよびルールソースは書類の内容整理および家族間の見守り補助を目的としたものであり、医療・服薬・行政手続き・金銭・法務に関する最終判断は、必ずご本人・ご家族および医療機関・自治体等の公式窓口へご確認ください。
* 本リポジトリに含まれるサンプル書類内の自治体名・医療機関名・事業者名・氏名・住所・電話番号・口座番号はすべて動作確認用の架空データです。
* 本プロジェクトは [MIT License](LICENSE) のもとで公開されています。
