# ヒトコト（Hitokoto） ― 情報過多を削ぎ落とす、たった1行の引き算AI

複雑な役所通知・病院の予約票・怪しいDMなどの情報過多な書類から、高齢者やデジタル疲れを抱える人向けに **「絵文字1個＋20文字以内のたった1行」** だけを返す、**外部連携なし・単体動作の Gemini スキル** です。

外部ストレージやチャットツールへの接続待ちを一切なくし、**「写真を撮って送れば数秒で1行が返る」** 体験に振り切りました。さらにスキルの中に **見守り者が少しずつ背景を書き足せる余白（事前情報欄）** を用意しており、最初は未記入のまま使い始めて、後から1行ずつ育てていけます。

> **Web紹介・ワンクリックコピーページ**：[https://takumayoshigai.github.io/hitokoto/](https://takumayoshigai.github.io/hitokoto/) ｜ **対応環境**：Gemini（無料版・有料版） ｜ **ライセンス**：[MIT](LICENSE)
>
> ※ 旧版の保管先：Google ドライブ連携版は `archive/gemini-skills` ブランチ、Gemini Notebook 版は `archive/gemini-notebook` ブランチに保管しています。

---

## 🔍 ビフォー／アフター（通常のAIとの違い）

通常のAIが「親切にすべてを説明しようとする（足し算）」のに対し、ヒトコトは**「迷わせない1行だけを返す（引き算）」**ことと、**「判断に迷う背景不足は安全に保留して家族へつなぐ」**ことに徹しています。

| 書類の例 | 通常のAI（足し算） | ヒトコト：通常モード（引き算） | 家族レポート ＆ 育成（見守り者向け） |
| :--- | :--- | :--- | :--- |
| **役所の健診・納付通知**<br>（約1,800字・条例・3コース表・免除条件※1〜※6） | 長文の制度解説・コース比較・免除要件の箇条書きがズラッと返る | `💰 12/25までに3千円振込`<br>（※事前情報未記入時は安全に保留） | `家族レポート` を添えると除外理由や注意点を整理 |
| **怪しい高額勧誘DM**<br>（赤帯の煽り・極小文字に月額12,800円×6回の定期購入罠） | 注意喚起と契約条件の解説が長文で返り、かえって判断に疲れる | `🗑️ 電話せずゴミ箱へ・家族に伝えて` | 極小文字の契約罠を検知して第1優先で電話を阻止 |
| **病院の外来予約票**<br>（専門薬剤名・絶食注意・駐車場・精算機手順） | 検査前の食事・服薬分岐や院内手順の長い説明が並ぶ | 未記入時：`✋ 触らず待って・家族に紙を見せて`<br>育成後：`🏥 火曜10時 保険証もつ` | 「確認1問」表示 → 見守り者が答えると確定1行＋**事前情報欄用コピペメモ**を生成 |

---

## ✨ 主な特徴

* **外部連携ゼロ・待ち時間なしで即応**
  * クラウドへの接続・検索・追記を一切行わないため、通信待ちやツール停止エラーが起きず、写真を送ってから数秒で1行が返ります。
* **未記入のまま即使える ＆ 1行ずつ育てられる余白**
  * [skills/hitokoto/SKILL.md](skills/hitokoto/SKILL.md) 内の「事前情報・カスタム設定」欄（および拡張用の [family_profile.md](skills/hitokoto/references/family_profile.md)）はすべて `（未記入）` のまま安全に動作します。分かることだけ見守り者が自由メモ欄に1行ずつ書き足すだけで精度が上がります。
* **判断保留ガード（推測で即断しない）**
  * 服薬状況（糖尿病薬・抗凝固薬など）や免除区分、契約有無が未記入・不明のまま AI が推測することはありません。迷う書類は必ず **`✋ 触らず待って・家族に紙を見せて`** と安全に止めます。
* **家族レポート ＆ スキル育成メモ生成**
  * 見守り者が「`家族レポート`」「`事前情報にまとめて`」と添えて確認すると、親へ LINE 等で送れる **確定1行**・**裏レポート**・**事前情報欄へ貼れる育成メモ** をチャット内でまとめて生成します。

---

## 🔄 全体のしくみ

```mermaid
flowchart TD
    P["親御さん：書類の写真を撮って @hitokoto へ送信"] --> Check{"スキル内の事前情報欄と照合<br>（未記入のままでOK）"}
    Check -->|"低リスク・事前情報で確認済"| Out1["💰 12/25までに3千円振込（20文字1行）"]
    Check -->|"背景未記入・高額・服薬リスク・期限切れ"| Out2["✋ 触らず待って・家族に紙を見せて"]
    Check -->|"悪質詐欺・定期購入トラップ"| Out3["🗑️ 電話せずゴミ箱へ・家族に伝えて"]

    Out2 -->|"親がLINE等で紙面の写真を送信"| Fam["見守り者：家族側の @hitokoto で「家族レポート」確認"]
    Fam -->|"「母は糖尿病の薬は飲んでないよ」"| Grow["① 親へ送る確定1行を生成<br>② 事前情報欄へ貼る育成メモ出力"]
    Grow -->|"LINE等で親へ返信"| Final["🏥 火曜10時 保険証もつ"]
    Grow -->|"気づいた時にスキル編集画面へ1行追記"| Check
```

---

## 🚀 クイックスタート（所要約3分・3ステップ）

詳しい手順とサンプル検証は [docs/hitokoto_guide.md](docs/hitokoto_guide.md) をご覧ください。

1. **スキルを Gemini へ登録する（ZIP アップロード または コピペ）**
   * **ZIP で登録する場合（PC 推奨）**：[GitHub Releases](https://github.com/TakumaYoshigai/hitokoto/releases/latest) から [hitokoto.zip](https://github.com/TakumaYoshigai/hitokoto/releases/latest/download/hitokoto.zip) をダウンロードし、解凍せずにそのまま Gemini の **「カスタマイズ ＞ スキル ＞ アップロード / インポート」** へ登録します。
   * **コピペで登録する場合（PC・スマホ両対応）**：[skills/hitokoto/SKILL.md](skills/hitokoto/SKILL.md) の本文（先頭 `---` 〜 `---` を除いた部分）をコピーし、Gemini の **「カスタマイズ ＞ スキル ＞ 作成」**（または「Gem を作成」）へ貼り付けて保存します（可能であれば [scam_and_noise_checklist.md](skills/hitokoto/references/scam_and_noise_checklist.md) も添付）。
2. **最初は「未記入」のまま使い始める（後から1行ずつ育成）**
   * 事前情報欄がすべて `（未記入）` のままでもすぐ使えます。すでに分かっている情報（例：糖尿病薬なし、通常課税世帯）があれば、スキル編集画面の「事前情報・カスタム設定」欄へ書き足しておけます。
3. **サンプルテキストで動作確認する**
   * [samples/](samples/) 配下の架空サンプル（[役所通知](samples/sample_01_city_notice.txt)・[怪しいDM](samples/sample_02_scam_dm.txt)・[病院の予約票](samples/sample_03_hospital_slip.txt)・[家族背景メモ](samples/sample_04_family_memo.txt)）をコピーしてチャットへ貼るだけで、通常判定・判断保留・`家族レポート` の動きをすぐ試せます。

---

## 📁 収録ファイル一覧

* [README.md](README.md) ― 本ドキュメント
* [index.html](index.html) ― GitHub Pages 用 紹介・ワンクリックコピー・ビジュアル導入ガイド
* [docs/hitokoto_guide.md](docs/hitokoto_guide.md) ― 導入・スキル育成・動作確認ガイド
* [skills/hitokoto/SKILL.md](skills/hitokoto/SKILL.md) ― 単体『ヒトコト』スキル本体（20文字1行ルール＋事前情報・育成余白＋家族レポートモード）
* [skills/hitokoto/references/scam_and_noise_checklist.md](skills/hitokoto/references/scam_and_noise_checklist.md) ― 詐欺DM・判断保留・視覚ノイズ判定チェックリスト
* [skills/hitokoto/references/family_profile.md](skills/hitokoto/references/family_profile.md) ― 拡張用 家族プロフィールテンプレート（未記入でもOK）
* [samples/sample_01_city_notice.txt](samples/sample_01_city_notice.txt) ― 架空の自治体 健診・振込通知（テキスト）
* [samples/sample_02_scam_dm.txt](samples/sample_02_scam_dm.txt) ― 架空の怪しい高額勧誘DM（テキスト）
* [samples/sample_03_hospital_slip.txt](samples/sample_03_hospital_slip.txt) ― 架空の病院 外来予約票・注意書き（テキスト）
* [samples/sample_04_family_memo.txt](samples/sample_04_family_memo.txt) ― 事前情報育成テスト用の架空の家族・ケアマネジャー背景メモ
* [scripts/build_and_verify.py](scripts/build_and_verify.py) ― スキルパッケージ（`dist/hitokoto.zip`）ビルド＆整合性検証スクリプト
* [GitHub Releases（配布用 ZIP）](https://github.com/TakumaYoshigai/hitokoto/releases/latest) ― `hitokoto.zip` をタグ連動で自動ビルド・配布
* `assets/` ― GitHub Pages 用の説明イラスト一式（`.jpg`）
* [AGENTS.md](AGENTS.md) ― Antigravity 向けリポジトリ開発ルール
* `.github/workflows/` ― CI 検証・Release 自動配布ワークフロー（`verify.yml` / `release.yml`）

---

## ⚖️ 免責事項 ＆ ライセンス

* 本スキルは書類の内容整理および家族間の見守り補助を目的としたものであり、医療・服薬・行政手続き・金銭・法務に関する最終判断は、必ずご本人・ご家族および医療機関・自治体等の公式窓口へご確認ください。
* 本リポジトリに含まれるサンプル書類内の自治体名・医療機関名・事業者名・氏名・住所・電話番号・口座番号はすべて動作確認用の架空データです。
* 本プロジェクトは [MIT License](LICENSE) のもとで公開されています。
