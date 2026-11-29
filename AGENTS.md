# ヒトコト（Hitokoto）リポジトリ開発ルール

## プロジェクト概要

本リポジトリは、Gemini Skills パッケージである親側スキル `hitokoto`（`skills/hitokoto/`）および家族側スキル `hitokoto-family`（`skills/hitokoto-family/`）と、動作確認用サンプル（`samples/`）を管理するリポジトリです。

## 2スキル間の同期ルール

- `skills/hitokoto/references/family_context_template.md` と `skills/hitokoto-family/references/family_context_template.md` は、常に完全一致（同一内容）に保つこと。
- 共有フォルダ命名規約（親フォルダ `ヒトコト_家族共有_[呼び名]` / `ヒトコト_家族共有` は手動作成前提でスキルからフォルダ作成しない、親フォルダ直下の `家族プロフィール_[呼び名]`、日付付きドキュメント `YYYY-MM-DD_【要確認】` / `YYYY-MM-DD_【ログ】`）を変更する場合は、`skills/hitokoto/SKILL.md`・`skills/hitokoto-family/SKILL.md`・両 `family_context_template.md`・`docs/gemini_skill_guide.md`・`README.md` を一括で整合させること。

## 配布用 ZIP パッケージのビルドと検証

- `dist/` は `.gitignore` 対象（Git 管理外）とし、配布用 ZIP は `v*` タグの GitHub Actions（`.github/workflows/release.yml`）で自動ビルド・検証して GitHub Releases へ添付する。
- `skills/hitokoto/` または `skills/hitokoto-family/` を編集したら、必ず `python3 .agents/skills/build-skill-packages/scripts/build_and_verify.py`（Windows では `.agents/skills/build-skill-packages/scripts/build_and_verify.ps1`）を実行し、ビルドと整合性検証がすべて PASS することを確認すること（生成した `dist/*.zip` はコミットしない）。
- ZIP のエントリパスは `hitokoto/SKILL.md`、`hitokoto/references/...`（および `hitokoto-family/SKILL.md`、`hitokoto-family/references/...`）のように各スキルフォルダをルートとし、POSIX 互換のスラッシュ区切り（`/`）を使うこと。
- OS 生成ファイル（`.DS_Store`、`Thumbs.db`、`desktop.ini`）や Git 管理対象外のローカルファイルを ZIP に混入させないこと。
- ビルド時は ZIP 内エントリ一覧・サイズ・SHA-256 が実ファイル構成と一致することを検証すること。

## 設計不変条件とプライバシー保護

- 親側スキル `hitokoto` の通常モード出力規約（`[絵文字1個] [日本語20文字以内の1行]` のみ、前置き・長文解説・ログリンク禁止）および判断保留ガード（背景未記入時は推測せず家族相談モードへ）を損なわないこと。
- 機微情報マスク規約（マイナンバー・暗証番号は記録禁止、口座番号・カード番号等は末尾4桁以外を `****` で伏せ字）を維持すること。
- `samples/` 配下のサンプル（`.txt`）は架空データのみで構成し、実在の個人情報・機関情報・電話番号・口座番号を含めないこと。`index.html` やガイド記載の期待出力・重要情報（差出人・金額・期限・日時等）と整合性を保つこと。

## ドキュメント同期

- 公開ファイルの追加・削除・構成変更やスキル仕様変更時は、`README.md` および `docs/gemini_skill_guide.md` を同時に更新すること。

## 開発用 Antigravity 設定（`.agents/`）の使い分け

- 成果物スキル（`skills/`）は Gemini 配布用であり、Antigravity 自身のスキルとしては登録しない（開発時の誤発動防止）。
- `.agents/rules/` にファイル種別ごとの詳細ルール（`skill-authoring.md`・`sample-data.md`）を配置し、編集対象に応じて自動適用する。
- スキル編集後の ZIP 再生成・整合性確認には `.agents/skills/build-skill-packages/` を使用する。
- 挙動のドライラン検証には `skill-simulator`、2スキル間整合性やプロンプト品質の監査には `skill-reviewer` サブエージェントを活用する。
