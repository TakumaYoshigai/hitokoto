#!/usr/bin/env python3
"""Build and verify distributable skill ZIP packages for Hitokoto."""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import sys
import tempfile
import zipfile
from pathlib import Path

EXCLUDED_NAMES = {".DS_Store", "Thumbs.db", "desktop.ini"}
SKILL_NAMES = ["hitokoto", "hitokoto-family"]


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest().upper()


def get_skill_disk_files(skill_dir: Path) -> list[Path]:
    files: list[Path] = []
    for root, dirs, filenames in os.walk(skill_dir):
        dirs[:] = sorted(d for d in dirs if d != ".local")
        for filename in sorted(filenames):
            if filename in EXCLUDED_NAMES:
                continue
            full_path = Path(root) / filename
            rel = full_path.relative_to(skill_dir).as_posix()
            if re.search(r"(^|/)\.local(/|$)", rel):
                continue
            files.append(full_path)
    return sorted(files, key=lambda p: p.as_posix())


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Build and verify Hitokoto skill ZIP packages."
    )
    parser.add_argument(
        "--check-only",
        action="store_true",
        help="Verify existing ZIP packages without overwriting them.",
    )
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parents[4]
    results: list[tuple[str, bool, str]] = []
    has_failure = False

    def add_result(check: str, passed: bool, detail: str) -> None:
        nonlocal has_failure
        if not passed:
            has_failure = True
        results.append((check, passed, detail))

    # 1. 2スキル間テンプレート同期チェック
    tpl1 = repo_root / "skills/hitokoto/references/family_context_template.md"
    tpl2 = repo_root / "skills/hitokoto-family/references/family_context_template.md"
    if tpl1.is_file() and tpl2.is_file():
        h1 = sha256_bytes(tpl1.read_bytes())
        h2 = sha256_bytes(tpl2.read_bytes())
        same = h1 == h2
        add_result(
            "テンプレート同期",
            same,
            "両スキルの family_context_template.md が完全一致"
            if same
            else f"SHA256不一致 ({h1} vs {h2})",
        )
    else:
        add_result("テンプレート同期", False, "テンプレートファイルが見つかりません")

    # 2. SKILL.md フロントマター検証
    for name in SKILL_NAMES:
        skill_md = repo_root / f"skills/{name}/SKILL.md"
        if not skill_md.is_file():
            add_result(f"フロントマター ({name})", False, "SKILL.md が見つかりません")
            continue
        raw = skill_md.read_text(encoding="utf-8")
        fm_match = re.match(r"(?s)^---\r?\n(.*?)\r?\n---(?:\r?\n|$)", raw)
        if not fm_match:
            add_result(f"フロントマター ({name})", False, "YAML フロントマターがありません")
            continue
        fm = fm_match.group(1)
        name_match = re.search(r"(?m)^name:\s*([^\r\n]+?)\s*$", fm)
        name_ok = bool(name_match and name_match.group(1).strip("\"'") == name)
        desc_ok = bool(
            re.search(r"(?m)^description:\s*\S", fm)
            or re.search(r"(?m)^description:\s*[>|][-+]?\r?\n\s+\S", fm)
        )
        add_result(
            f"フロントマター ({name})",
            name_ok and desc_ok,
            f"name={name} ({name_ok}), description={desc_ok}",
        )

    # 3. ビルド（--check-only 未指定時）と ZIP エントリ・整合性検証
    dist_dir = repo_root / "dist"
    if not args.check_only:
        dist_dir.mkdir(parents=True, exist_ok=True)
        for name in SKILL_NAMES:
            skill_dir = repo_root / "skills" / name
            zip_path = dist_dir / f"{name}.zip"
            fd, tmp_name = tempfile.mkstemp(
                dir=dist_dir, prefix=f".{name}.zip.", suffix=".tmp"
            )
            os.close(fd)
            tmp_path = Path(tmp_name)
            try:
                with zipfile.ZipFile(
                    tmp_path, "w", compression=zipfile.ZIP_DEFLATED
                ) as zf:
                    for file_path in get_skill_disk_files(skill_dir):
                        rel = file_path.relative_to(skill_dir).as_posix()
                        zf.write(file_path, f"{name}/{rel}")
                os.replace(tmp_path, zip_path)
            except Exception:
                if tmp_path.exists():
                    tmp_path.unlink()
                raise

    for name in SKILL_NAMES:
        skill_dir = repo_root / "skills" / name
        zip_path = dist_dir / f"{name}.zip"
        if not zip_path.is_file():
            if args.check_only:
                add_result(
                    f"ZIP 検証 ({name}.zip)",
                    True,
                    "未生成（Git管理外・配布時は自動ビルド、ローカル生成はオプションなしで実行）",
                )
            else:
                add_result(f"ZIP 検証 ({name}.zip)", False, "ZIP ファイルが存在しません")
            continue

        disk_map: dict[str, tuple[int, str]] = {}
        for file_path in get_skill_disk_files(skill_dir):
            rel = file_path.relative_to(skill_dir).as_posix()
            data = file_path.read_bytes()
            disk_map[f"{name}/{rel}"] = (len(data), sha256_bytes(data))

        zip_map: dict[str, tuple[int, str]] = {}
        bad_entries: list[str] = []
        with zipfile.ZipFile(zip_path, "r") as zf:
            for info in zf.infolist():
                entry_name = info.filename
                if (
                    "\\" in entry_name
                    or re.search(r"(^|/)\.local(/|$)", entry_name)
                    or re.search(r"(^|/)(\.DS_Store|Thumbs\.db|desktop\.ini)$", entry_name)
                ):
                    bad_entries.append(entry_name)
                if entry_name.endswith("/"):
                    continue
                data = zf.read(entry_name)
                zip_map[entry_name] = (len(data), sha256_bytes(data))

        keys_match = sorted(disk_map.keys()) == sorted(zip_map.keys())
        mismatched = [
            k for k, v in disk_map.items() if k not in zip_map or zip_map[k] != v
        ]
        zip_ok = (len(bad_entries) == 0) and keys_match and (len(mismatched) == 0)
        detail = (
            f"{len(zip_map)} 件一致（POSIX パス・不要ファイル混入なし）"
            if zip_ok
            else f"bad={len(bad_entries)}, keysMatch={keys_match}, mismatch={', '.join(mismatched)}"
        )
        add_result(f"ZIP 検証 ({name}.zip)", zip_ok, detail)

    # 4. 公開リンク切れ検証
    broken_links: list[str] = []
    total_links = 0
    for rel_md in ["README.md", "docs/gemini_skill_guide.md"]:
        md_path = repo_root / rel_md
        md_text = md_path.read_text(encoding="utf-8")
        for m in re.finditer(r"\[[^\]]+\]\(([^)#\s]+)(?:#[^)]*)?\)", md_text):
            href = m.group(1)
            if re.match(r"^(https?|mailto|file):", href):
                continue
            total_links += 1
            target = (md_path.parent / href).resolve()
            if not target.exists():
                broken_links.append(f"{rel_md}: {href}")

    for rel_html in ["index.html", "samples/index.html"]:
        html_path = repo_root / rel_html
        if not html_path.is_file():
            continue
        html_text = html_path.read_text(encoding="utf-8")
        for m in re.finditer(r'href="([^"#]+)(?:#[^"]*)?"', html_text):
            href = m.group(1)
            if re.match(r"^(https?|mailto|javascript):", href):
                continue
            total_links += 1
            target = (html_path.parent / href).resolve()
            if not target.exists():
                broken_links.append(f"{rel_html}: {href}")

    add_result(
        "公開リンク検証",
        len(broken_links) == 0,
        f"計 {total_links} 件の相対リンクが正常（切れ 0 件）"
        if not broken_links
        else f"リンク切れ: {'; '.join(broken_links)}",
    )

    # 5. 非公開ファイル非リーク & AGENTS.md チェック
    private_patterns: list[str] = []
    local_dir = repo_root / ".local"
    if local_dir.is_dir():
        for lf in local_dir.rglob("*"):
            if lf.is_file():
                for candidate in (lf.name, lf.stem):
                    if len(candidate) >= 4:
                        escaped = re.escape(candidate)
                        if escaped not in private_patterns:
                            private_patterns.append(escaped)

    public_doc_files: list[Path] = []
    for rel_path in [
        "README.md",
        "index.html",
        "LICENSE",
        "docs/gemini_skill_guide.md",
        "AGENTS.md",
        ".agents/rules/skill-authoring.md",
        ".agents/rules/sample-data.md",
        ".agents/skills/build-skill-packages/SKILL.md",
    ]:
        full = repo_root / rel_path
        if full.is_file():
            public_doc_files.append(full)

    for dir_name in ["skills", "samples", ".agents/agents"]:
        full_dir = repo_root / dir_name
        if full_dir.is_dir():
            public_doc_files.extend(p for p in full_dir.rglob("*") if p.is_file())

    doc_regex = re.compile("|".join([r"\.local", *private_patterns]))
    leak_hits: list[str] = []
    for pf in public_doc_files:
        txt = pf.read_text(encoding="utf-8")
        if doc_regex.search(txt):
            leak_hits.append(pf.relative_to(repo_root).as_posix())

    if private_patterns:
        script_regex = re.compile("|".join(private_patterns))
        for rel_path in [
            ".gitignore",
            ".agents/skills/build-skill-packages/scripts/build_and_verify.ps1",
            ".agents/skills/build-skill-packages/scripts/build_and_verify.py",
        ]:
            full = repo_root / rel_path
            if full.is_file() and script_regex.search(full.read_text(encoding="utf-8")):
                leak_hits.append(rel_path)

    add_result(
        "非公開ファイル非リーク",
        len(leak_hits) == 0,
        "公開ファイル・スキル・サンプル・スクリプトに混入なし"
        if not leak_hits
        else f"検出: {', '.join(leak_hits)}",
    )

    agents_path = repo_root / "AGENTS.md"
    if agents_path.is_file():
        agents_bytes = agents_path.read_bytes()
        first_line = agents_path.read_text(encoding="utf-8").splitlines()[0] if agents_bytes else ""
        agents_ok = (len(agents_bytes) < 24000) and (first_line != "---")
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

    mode_label = "CheckOnly" if args.check_only else "Build + Verify"
    print(f"RESULT: PASS ({mode_label})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
