---
trigger: glob
globs: "**/samples/**/*.html, **/samples/**/*.txt"
description: "samples/ 配下の検証用サンプル書類・ランチャーを編集する際の架空データ・整合性規約"
---

# サンプル書類・ランチャーの編集ルール

`samples/` 配下の `.html` および `.txt` を作成・編集する際は、以下の規約を必ず遵守すること。

## 1. 完全架空データ厳守

- 自治体名・医療機関名・事業者名・氏名・住所・電話番号・口座番号・URL・メールアドレスはすべて架空データのみで構成し、実在の個人情報や機関情報を含めないこと。

## 2. `.html` と `.txt` の内容整合

- 同一番号のサンプル（`sample_01_city_notice.{html,txt}`、`sample_02_scam_dm.{html,txt}`、`sample_03_hospital_slip.{html,txt}`）では、差出人・金額・期限・日時・罠条件（極小文字の定期購入条件等）・重要注意点を必ず一致させること。

## 3. `samples/index.html` との同期

- 各サンプルを変更した場合は、`samples/index.html` 上の「期待されるヒトコト（20文字以内）」・概要説明・ファイルリンク（`../docs/gemini_skill_guide.md`、`../skills/...`、`dist/*.zip` 表記など）が実態と一致しているか確認・更新すること。

## 4. 撮影・印刷互換の維持

- 各ビジュアル書類 HTML にある「📷 撮影用モード」ボタン・ツールバー表示切替・`@media print` スタイル・一覧への戻りリンク（`index.html`）の動作を壊さないこと。
