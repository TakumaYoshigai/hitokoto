# ヒトコト（Hitokoto） ― 情報過多を削ぎ落とす、たった1行の引き算AI

複雑な役所通知・病院の予約票・怪しいDMなどの情報過多な書類から、高齢者やデジタル疲れを抱える人向けに **「絵文字1個＋20文字以内のたった1行」** だけを抽出し、離れて暮らす家族と Google ドライブ経由で安全に見守り連携できる **Gemini Skills パッケージ** です。

専用アプリのインストールやサーバー構築は不要で、いつもの **Gemini** と **Google ドライブ** だけで今日から使えます。

---

## ✨ 主な特徴

* **極限の引き算（20文字1行）**
  * 前置き・長文解説・複数の選択肢をすべて禁止し、「`💰 11/25までに3千円振込`」「`🗑️ 広告です。ゴミ箱へ`」のように迷わず即断できる1行だけを返します。
* **背景不足は独断せず判断保留**
  * 服薬状況（糖尿病薬・抗凝固薬など）や契約有無、免除区分が書類だけで分からない場合は、AIが推測せず **`✋ 触らず待って・家族へ連絡済`** と安全に保留し、家族へ「確認したい1問」付きの相談メモを作成します。
* **親子2スキル連携 ＆ 複数人対応**
  * 親側スキル `hitokoto` と家族側スキル `hitokoto-family` が、共有フォルダ **`ヒトコト_家族共有_[呼び名]`** を挟んで連携します。家族がチャットで1問答えるだけで共有の **`家族プロフィール`** が自動で育ち、複数人（母・父・義父母など）を見守る場合の取り違え防止ガードも備えています。
* **全件見守りログ ＆ 機微情報マスク**
  * 判読できた日常書類も `【ログ】` として日別フォルダへ静かに記録し、誤判定を防ぐ安全網として機能します（本人チャットにはログ通知を出さず1行だけを維持）。マイナンバー・暗証番号は保存せず、口座番号・カード番号等は末尾4桁以外を `****` で伏せ字にします。

---

## 🔄 全体のしくみ

```text
【親側】/hitokoto ──▶ 「💰 11/25までに3千円振込」（通常時は1行のみ）
                   └─▶ 背景不明・高リスク時は「✋ 触らず待って・家族へ連絡済」
                           │
                           ▼
      Google ドライブ「ヒトコト_家族共有_[呼び名]」
      ├── 家族プロフィール_[呼び名]     ← 親フォルダ直下に固定
      └── YYYY-MM-DD/
          ├── 【要確認】〇〇           ← 確認1問付きの相談メモ
          └── 【ログ】〇〇             ← 日常見守り・監査ログ
                           ▲
                           │ 「母は糖尿病の薬は飲んでないよ」と一言返すだけ
【子側】/hitokoto-family ──┘
         ├─ ① 【要確認】メモへ [確認済] を追記
         ├─ ② 家族プロフィール_母 を自動更新（次回から親側AIが即断）
         └─ ③ 親へそのまま送れる20文字1行「🏥 火曜10時 保険証もつ」を生成
```

---

## 🚀 クイックスタート（所要約5分・4ステップ）

1. **スキルを Gemini へ登録する**
   * [docs/gemini_skill_guide.md](docs/gemini_skill_guide.md) の手順に従い、Gemini の「カスタマイズ ＞ スキル」から親側 `dist/hitokoto.zip` と家族側 `dist/hitokoto-family.zip` をアップロードします。
2. **親側で初期設定を実行して共有する**
   * 親側の Gemini チャットで **`/hitokoto 初期設定 母`**（1人運用なら `そのまま`）を実行すると、`ヒトコト_家族共有_母` と直下の `家族プロフィール_母` が自動生成されます。
   * Google ドライブでその親フォルダを開き、家族の Gmail アドレスを指定して **「編集者」権限** で共有します。
3. **家族側でショートカット追加 ＆ 接続テスト**
   * 家族側の Google ドライブ「共有アイテム」から親フォルダを1度開き、**「整理 ＞ ショートカットを追加」** でマイドライブへ配置します。
   * 家族側の Gemini チャットで **`/hitokoto-family 接続テスト`** を実行し、`✅ 接続OK` を確認します。
4. **サンプル書類で動作確認する**
   * [samples/index.html](samples/index.html) をブラウザで開き、架空の「役所通知」「怪しいDM」「病院の予約票」で `/hitokoto` と `/hitokoto-family` の動作を試せます。

---

## 📁 収録ファイル一覧

* [README.md](README.md) ― 本ドキュメント
* [docs/gemini_skill_guide.md](docs/gemini_skill_guide.md) ― スキルの導入手順 ＆ 2スキル連携・Gemini Live 活用ガイド
* `dist/hitokoto.zip` ― 親側スキルを Gemini へそのままアップロードできるパッケージ一式
* [skills/hitokoto/SKILL.md](skills/hitokoto/SKILL.md) ― 親側『ヒトコト』スキル本体定義（20文字以内ルール＋日別 `【ログ】`/`【要確認】` 記録＋セットアップモード）
* [skills/hitokoto/references/scam_and_noise_checklist.md](skills/hitokoto/references/scam_and_noise_checklist.md) ― スキル同梱の詐欺DM・判断保留・視覚ノイズ判定チェックリスト
* [skills/hitokoto/references/family_context_template.md](skills/hitokoto/references/family_context_template.md) ― 家族プロフィール（背景メモ）テンプレート
* `dist/hitokoto-family.zip` ― 家族側スキルを Gemini へそのままアップロードできるパッケージ一式
* [skills/hitokoto-family/SKILL.md](skills/hitokoto-family/SKILL.md) ― 家族側『ヒトコト・ファミリー』スキル本体定義（複数人横断要約＋取り違え防止ガード＋プロフィール自動育成＋接続テスト）
* [skills/hitokoto-family/references/family_context_template.md](skills/hitokoto-family/references/family_context_template.md) ― 家族側スキル同梱の家族プロフィールテンプレート
* [samples/index.html](samples/index.html) ― 動作確認用サンプル書類ランチャーページ
* `samples/sample_01_city_notice.{html,txt}` ― 架空の自治体 健診・振込通知
* `samples/sample_02_scam_dm.{html,txt}` ― 架空の怪しい高額勧誘DM
* `samples/sample_03_hospital_slip.{html,txt}` ― 架空の病院 外来予約票・注意書き
* [samples/sample_04_family_memo.txt](samples/sample_04_family_memo.txt) ― `/hitokoto-family` 初期テスト用の架空の家族・ケアマネジャー背景メモ
* [AGENTS.md](AGENTS.md) ― Antigravity 向けリポジトリ開発ルール
* `.agents/` ― Antigravity 向け開発補助設定（詳細ルール・ZIP 生成検証スキル・QA/レビュー用サブエージェント）

---

> ※ 本リポジトリに含まれるサンプル書類内の自治体名・医療機関名・事業者名・氏名・住所・電話番号・口座番号はすべて動作確認用の架空データです。
