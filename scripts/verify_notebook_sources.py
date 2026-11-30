#!/usr/bin/env python3
"""Verify Gemini Notebook sources, docs, links, and repository invariants for Hitokoto."""

from __future__ import annotations

import re
import sys
from pathlib import Path

MAX_CUSTOM_INSTRUCTION_CHARS = 10_000
MAX_AGENTS_BYTES = 24_000
DOT_LOCAL = "." + "local"

REQUIRED_FILES = [
    "notebook/hitokoto_rules_source.md",
    "notebook/source.html",
    "notebook/family_profile_template.md",
    "notebook/chat_custom_instruction.md",
    "docs/gemini_notebook_guide.md",
    "README.md",
    "index.html",
    "AGENTS.md",
]

LEGACY_TERMS = [
    "ヒトコト記録",
    "@hitokoto-family",
    "@hitokoto",
    "ショートカット",
]


def main() -> int:
    repo_root = Path(__file__).resolve().parents[1]
    results: list[tuple[str, bool, str]] = []
    has_failure = False

    def add_result(check: str, passed: bool, detail: str) -> None:
        nonlocal has_failure
        if not passed:
            has_failure = True
        results.append((check, passed, detail))

    # 1. 必須ファイル存在確認
    missing_files = [rel for rel in REQUIRED_FILES if not (repo_root / rel).is_file()]
    add_result(
        "必須ファイル存在",
        len(missing_files) == 0,
        f"必須 {len(REQUIRED_FILES)} ファイルすべて存在"
        if not missing_files
        else f"未検出: {', '.join(missing_files)}",
    )

    # 2. チャット用カスタム指示の文字数チェック
    ci_path = repo_root / "notebook/chat_custom_instruction.md"
    if ci_path.is_file():
        ci_raw = ci_path.read_text(encoding="utf-8")
        m = re.search(r"```text\r?\n(.*?)\r?\n```", ci_raw, re.S)
        if m:
            ci_len = len(m.group(1))
            ci_ok = 1 <= ci_len <= MAX_CUSTOM_INSTRUCTION_CHARS
            add_result(
                "カスタム指示文字数",
                ci_ok,
                f"{ci_len}/{MAX_CUSTOM_INSTRUCTION_CHARS} 文字",
            )
        else:
            add_result(
                "カスタム指示文字数",
                False,
                "```text コードブロックが見つかりません",
            )
    else:
        add_result("カスタム指示文字数", False, "ファイルが存在しません")

    # 3. ルールソース MD / HTML 同期チェック（第1〜第8章）
    md_rules_path = repo_root / "notebook/hitokoto_rules_source.md"
    html_rules_path = repo_root / "notebook/source.html"
    if md_rules_path.is_file() and html_rules_path.is_file():
        md_text = md_rules_path.read_text(encoding="utf-8")
        html_text = html_rules_path.read_text(encoding="utf-8")
        md_nums = re.findall(r"^##\s+(\d+)\.", md_text, re.M)
        html_nums = re.findall(r"<h2>\s*(\d+)\.", html_text)
        expected = [str(i) for i in range(1, 9)]
        sync_ok = (md_nums == expected) and (html_nums == expected)
        add_result(
            "ルールソース同期 (MD/HTML)",
            sync_ok,
            f"第1〜第8章が完全一致 ({len(expected)}章)"
            if sync_ok
            else f"MD={md_nums}, HTML={html_nums}",
        )
    else:
        add_result("ルールソース同期 (MD/HTML)", False, "ソースファイルが不足しています")

    # 4. notebook/ 配下の旧スキル用語非混入チェック
    legacy_hits: list[str] = []
    notebook_dir = repo_root / "notebook"
    if notebook_dir.is_dir():
        for nb_file in sorted(p for p in notebook_dir.iterdir() if p.is_file()):
            txt = nb_file.read_text(encoding="utf-8")
            for term in LEGACY_TERMS:
                if term in txt:
                    legacy_hits.append(f"{nb_file.name}: {term}")
    add_result(
        "旧用語非混入 (notebook/)",
        len(legacy_hits) == 0,
        "旧スキル・ドライブ用語の混入なし"
        if not legacy_hits
        else f"検出: {'; '.join(legacy_hits)}",
    )

    # 5. 公開リンク切れチェック
    broken_links: list[str] = []
    total_links = 0

    md_targets = [
        repo_root / "README.md",
        repo_root / "docs/gemini_notebook_guide.md",
        *sorted((repo_root / "notebook").glob("*.md")),
    ]
    for md_path in md_targets:
        if not md_path.is_file():
            continue
        md_txt = md_path.read_text(encoding="utf-8")
        for m in re.finditer(r"\[[^\]]+\]\(([^)#\s]+)(?:#[^)]*)?\)", md_txt):
            href = m.group(1)
            if re.match(r"^(https?|mailto|file):", href):
                continue
            total_links += 1
            target = (md_path.parent / href).resolve()
            if not target.exists():
                broken_links.append(
                    f"{md_path.relative_to(repo_root).as_posix()}: {href}"
                )

    for html_path in [repo_root / "index.html", repo_root / "notebook/source.html"]:
        if not html_path.is_file():
            continue
        html_txt = html_path.read_text(encoding="utf-8")
        for m in re.finditer(r'(?:href|src)="([^"#]+)(?:#[^"]*)?"', html_txt):
            href = m.group(1)
            if re.match(r"^(https?|mailto|javascript|data):", href):
                continue
            total_links += 1
            target = (html_path.parent / href).resolve()
            if not target.exists():
                broken_links.append(
                    f"{html_path.relative_to(repo_root).as_posix()}: {href}"
                )

    add_result(
        "公開リンク検証",
        len(broken_links) == 0,
        f"計 {total_links} 件の相対リンクが正常（切れ 0 件）"
        if not broken_links
        else f"リンク切れ: {'; '.join(broken_links)}",
    )

    # 6. 非公開ファイル非リークチェック
    private_patterns: list[str] = []
    local_dir = repo_root / DOT_LOCAL
    if local_dir.is_dir():
        for lf in local_dir.rglob("*"):
            if lf.is_file():
                for candidate in (lf.name, lf.stem):
                    if len(candidate) >= 4:
                        escaped = re.escape(candidate)
                        if escaped not in private_patterns:
                            private_patterns.append(escaped)

    public_files: list[Path] = []
    for rel in ["README.md", "index.html", "LICENSE", "AGENTS.md"]:
        full = repo_root / rel
        if full.is_file():
            public_files.append(full)
    for dir_name in ["notebook", "docs", "samples", "scripts", ".agents"]:
        full_dir = repo_root / dir_name
        if full_dir.is_dir():
            public_files.extend(p for p in full_dir.rglob("*") if p.is_file())

    leak_regex = re.compile("|".join([re.escape(DOT_LOCAL), *private_patterns]))
    leak_hits: list[str] = []
    for pf in public_files:
        txt = pf.read_text(encoding="utf-8")
        if leak_regex.search(txt):
            leak_hits.append(pf.relative_to(repo_root).as_posix())

    add_result(
        "非公開ファイル非リーク",
        len(leak_hits) == 0,
        "公開ファイル・ソース・サンプル・スクリプトに混入なし"
        if not leak_hits
        else f"検出: {', '.join(leak_hits)}",
    )

    # 7. AGENTS.md 規約チェック
    agents_path = repo_root / "AGENTS.md"
    if agents_path.is_file():
        agents_bytes = agents_path.read_bytes()
        first_line = (
            agents_path.read_text(encoding="utf-8").splitlines()[0]
            if agents_bytes
            else ""
        )
        agents_ok = (len(agents_bytes) < MAX_AGENTS_BYTES) and (first_line != "---")
        add_result(
            "AGENTS.md 規約",
            agents_ok,
            f"{len(agents_bytes)} バイト, フロントマターなし={first_line != '---'}",
        )
    else:
        add_result("AGENTS.md 規約", False, "AGENTS.md が見つかりません")

    for check, passed, detail in results:
        status = "PASS" if passed else "FAIL"
        print(f"[{status}] {check}: {detail}")

    if has_failure:
        print("RESULT: FAIL")
        return 1

    print("RESULT: PASS (Verify Notebook Sources)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
