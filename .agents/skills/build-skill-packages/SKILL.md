---
name: build-skill-packages
description: skills/hitokoto と skills/hitokoto-family の配布用 ZIP（dist/hitokoto.zip・dist/hitokoto-family.zip）を POSIX 互換パスで再生成し、テンプレート同期・フロントマター・リンク切れ・非公開ファイル非混入を一括検証する開発用スキル。スキル定義やドキュメントの更新後、またはパッケージ再ビルド・整合性チェック時に使用する。
---

# スキルパッケージ再生成・整合性検証スキル

`skills/hitokoto/` や `skills/hitokoto-family/`、またはドキュメント・サンプルを更新した際に、配布用 ZIP の再生成とリポジトリ整合性チェックを一括で実行するための開発用スキルです。

## 実行手順

1. **配布用 ZIP の再生成と全体検証（スキル編集後）**
   - **Windows (PowerShell)**:
     ```powershell
     powershell -NoProfile -ExecutionPolicy Bypass -File .agents/skills/build-skill-packages/scripts/build_and_verify.ps1
     ```
   - **Linux / macOS (Python 3)**:
     ```bash
     python3 .agents/skills/build-skill-packages/scripts/build_and_verify.py
     ```
   - `dist/hitokoto.zip` および `dist/hitokoto-family.zip` を POSIX 互換のスラッシュ区切り（`/`）で原子的に再生成します。
   - OS 生成ファイル（`.DS_Store`・`Thumbs.db`・`desktop.ini`）や Git 対象外の非公開ローカルファイルを除外してパッケージ化します。

2. **読み取り専用の検証のみを実行（レビュー・確認時）**
   - **Windows (PowerShell)**:
     ```powershell
     powershell -NoProfile -ExecutionPolicy Bypass -File .agents/skills/build-skill-packages/scripts/build_and_verify.ps1 -CheckOnly
     ```
   - **Linux / macOS (Python 3)**:
     ```bash
     python3 .agents/skills/build-skill-packages/scripts/build_and_verify.py --check-only
     ```
   - ZIP を上書きせず、テンプレート同期・フロントマター・リンク・非リーク等を検査します（`dist/` 配下に ZIP が未生成の場合は「Git 管理外・自動ビルド対象」としてスキップし、存在する場合は内容一致を検証します）。

## 検証項目と合格基準

以下がすべて `PASS` となり、終了コード `0` で完了することを確認します。

1. **2 スキル間テンプレート同期**：`skills/hitokoto/references/family_context_template.md` と `skills/hitokoto-family/references/family_context_template.md` の SHA256 ハッシュが一致していること。
2. **`SKILL.md` フロントマター・本文・参照実在**：`hitokoto` / `hitokoto-family` ともに `name` が `^[a-z0-9]+(-[a-z0-9]+)*$`・64 文字以下でフォルダ名と一致、`description` が 1〜1,024 文字、`compatibility`（任意）が 500 文字以下、`SKILL.md` 本文が空欄でなく 500,000 文字以下かつ 10 MB 未満であること。また本文中の `references/...` 参照先がすべて実在すること。
3. **パッケージ制限 ＆ ZIP エントリ・内容一致**：各スキルの総ファイル数が 100 以下、ディレクトリ深さが 3 レベル以内、非圧縮合計および ZIP サイズが 100 MB 未満、ルート直下に `<name>/SKILL.md` が存在すること。ビルド実行時（または `dist/*.zip` が存在する場合）に、バックスラッシュ `\` や OS 不要ファイル（`.DS_Store`・`Thumbs.db`・`desktop.ini`・`__MACOSX`・`.pyc`）・非公開ローカルファイルを含まず、ファイル一覧・バイト長・SHA256 が `skills/<name>/` と完全一致すること。
4. **公開リンク切れ検証**：`README.md`、`index.html`、`docs/gemini_skill_guide.md` のローカル相対リンクがすべて実ファイルに解決すること。
5. **非公開ローカルファイル非リーク・`AGENTS.md` 規約**：公開ドキュメント・スキル・サンプルへ非公開ローカルファイルへの言及が漏れていないこと、および `AGENTS.md` がフロントマターなし・24,000 バイト未満であること。
