---
trigger: glob
globs: "**/samples/**/*.txt"
description: "samples/ 配下の検証用サンプルテキストを編集する際の架空データ・整合性規約"
---

# サンプルテキストの編集ルール

`samples/` 配下の `.txt` を作成・編集する際は、以下の規約を必ず遵守すること。

## 1. 完全架空データ厳守

- 自治体名・医療機関名・事業者名・氏名・住所・電話番号・口座番号・URL・メールアドレスはすべて架空データのみで構成し、実在の個人情報や機関情報を含めないこと。

## 2. ドキュメント・トップページとの整合

- 各サンプル（`sample_01_city_notice.txt`、`sample_02_scam_dm.txt`、`sample_03_hospital_slip.txt`、`sample_04_family_memo.txt`）を変更した場合は、`index.html`、`README.md`、`docs/gemini_notebook_guide.md` 記載の期待出力・期限・金額・日時・罠条件と一致しているか確認・更新すること。
