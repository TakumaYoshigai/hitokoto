#!/usr/bin/env python3
"""Build and verify the standalone Hitokoto skill package and repository consistency."""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import sys
import tempfile
import zipfile
from pathlib import Path

DOT_LOCAL = "." + "local"
EXCLUDED_NAMES = {".DS_Store", "Thumbs.db", "desktop.ini"}
EXCLUDED_DIRS = {DOT_LOCAL, "__MACOSX"}
SKILL_NAME = "hitokoto"
MAX_NAME_LEN = 64
MAX_DESC_LEN = 1024
MAX_COMPAT_LEN = 500
MAX_BODY_CHARS = 500_000
MAX_SKILL_MD_BYTES = 10 * 1024 * 1024
MAX_PACKAGE_FILES = 100
MAX_PACKAGE_DEPTH = 3
MAX_PACKAGE_BYTES = 100 * 1024 * 1024
MAX_AGENTS_BYTES = 24_000

BANNED_LEGACY_TERMS = [
    "Google ドライブ",
    "ヒトコト記録",
    "@hitokoto-family",
    "ショートカット",
    "Gemini Notebook",
    "NotebookLM",
]


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest().upper()


def extract_frontmatter_scalar(fm: str, key: str) -> str | None:
    lines = fm.splitlines()
    key_re = re.compile(rf"^{re.escape(key)}:[ \t]*(.*)$")
    for idx, line in enumerate(lines):
        m = key_re.match(line)
        if not m:
            continue
        rest = m.group(1).strip()
        if re.match(r"^[>|][-+]?$", rest):
            block_lines: list[str] = []
            for sub in lines[idx + 1 :]:
                if sub.strip() == "":
                    block_lines.append("")
                    continue
                if re.match(r"^[ \t]+", sub):
                    block_lines.append(sub.strip())
                else:
                    break
            joiner = " " if rest.startswith(">") else "\n"
            return joiner.join(part for part in block_lines if part != "").strip()
        if (rest.startswith('"') and rest.endswith('"')) or (
            rest.startswith("'") and rest.endswith("'")
        ):
            if len(rest) >= 2:
                rest = rest[1:-1]
        return rest
    return None


def get_skill_disk_files(skill_dir: Path) -> list[Path]:
    files: list[Path] = []
    for root, dirs, filenames in os.walk(skill_dir):
        dirs[:] = sorted(d for d in dirs if d not in EXCLUDED_DIRS)
        for filename in sorted(filenames):
            if filename in EXCLUDED_NAMES or filename.endswith(".pyc"):
                continue
            full_path = Path(root) / filename
            rel = full_path.relative_to(skill_dir).as_posix()
            if re.search(rf"(^|/){re.escape(DOT_LOCAL)}(/|$)", rel) or re.search(
                r"(^|/)__MACOSX(/|$)", rel
            ):
                continue
            files.append(full_path)
    return sorted(files, key=lambda p: p.as_posix())


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Build and verify the standalone Hitokoto skill package."
    )
    parser.add_argument(
        "--check-only",
        action="store_true",
        help="Verify existing ZIP package without overwriting it.",
    )
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parents[1]
    results: list[tuple[str, bool, str]] = []
    has_failure = False

    def add_result(check: str, passed: bool, detail: str) -> None:
        nonlocal has_failure
        if not passed:
            has_failure = True
        results.append((check, passed, detail))

    skill_dir = repo_root / "skills" / SKILL_NAME
    skill_md = skill_dir / "SKILL.md"

    # 1. SKILL.md フロントマター・本文・参照ファイル検証
    if not skill_md.is_file():
        add_result(f"フロントマター ({SKILL_NAME})", False, "SKILL.md が見つかりません")
        add_result(f"SKILL.md 本文 ({SKILL_NAME})", False, "SKILL.md が見つかりません")
        add_result(f"参照ファイル実在 ({SKILL_NAME})", False, "SKILL.md が見つかりません")
    else:
        raw_bytes = skill_md.read_bytes()
        raw = raw_bytes.decode("utf-8")
        fm_match = re.match(r"(?s)^---\r?\n(.*?)\r?\n---(?:\r?\n(.*))?$", raw)
        if not fm_match:
            add_result(
                f"フロントマター ({SKILL_NAME})", False, "YAML フロントマターがありません"
            )
            add_result(
                f"SKILL.md 本文 ({SKILL_NAME})", False, "YAML フロントマターがありません"
            )
            add_result(
                f"参照ファイル実在 ({SKILL_NAME})", False, "YAML フロントマターがありません"
            )
        else:
            fm = fm_match.group(1)
            body = fm_match.group(2) or ""

            name_val = extract_frontmatter_scalar(fm, "name") or ""
            name_fmt_ok = bool(re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", name_val))
            name_len_ok = 1 <= len(name_val) <= MAX_NAME_LEN
            name_match_ok = name_val == SKILL_NAME
            name_ok = name_fmt_ok and name_len_ok and name_match_ok

            desc_val = extract_frontmatter_scalar(fm, "description")
            desc_len = len(desc_val.strip()) if desc_val is not None else 0
            desc_ok = 1 <= desc_len <= MAX_DESC_LEN

            compat_val = extract_frontmatter_scalar(fm, "compatibility")
            compat_len = len(compat_val.strip()) if compat_val is not None else 0
            compat_ok = (compat_val is None) or (compat_len <= MAX_COMPAT_LEN)

            fm_detail = (
                f"name={name_val} (一致={name_match_ok}, 形式={name_fmt_ok}, {len(name_val)}/{MAX_NAME_LEN}文字), "
                f"description={desc_len}/{MAX_DESC_LEN}文字"
            )
            if compat_val is not None:
                fm_detail += f", compatibility={compat_len}/{MAX_COMPAT_LEN}文字"
            add_result(
                f"フロントマター ({SKILL_NAME})",
                name_ok and desc_ok and compat_ok,
                fm_detail,
            )

            body_nonempty = len(body.strip()) > 0
            body_chars = len(body)
            body_lines = len(body.splitlines())
            body_chars_ok = body_chars <= MAX_BODY_CHARS
            file_bytes = len(raw_bytes)
            file_bytes_ok = file_bytes < MAX_SKILL_MD_BYTES
            add_result(
                f"SKILL.md 本文 ({SKILL_NAME})",
                body_nonempty and body_chars_ok and file_bytes_ok,
                f"本文={body_chars}/{MAX_BODY_CHARS}文字, {body_lines}行 (非空={body_nonempty}), サイズ={file_bytes}バイト (<10MB)",
            )

            ref_paths = sorted(
                set(re.findall(r"references/[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*", body))
            )
            missing_refs = [rp for rp in ref_paths if not (skill_dir / rp).is_file()]
            add_result(
                f"参照ファイル実在 ({SKILL_NAME})",
                len(missing_refs) == 0,
                f"参照 {len(ref_paths)} 件すべて実在"
                if not missing_refs
                else f"未検出: {', '.join(missing_refs)}",
            )

    # 2. ビルド（--check-only 未指定時）と ZIP パッケージ検証
    dist_dir = repo_root / "dist"
    zip_path = dist_dir / f"{SKILL_NAME}.zip"
    if skill_dir.is_dir() and not args.check_only:
        dist_dir.mkdir(parents=True, exist_ok=True)
        fd, tmp_name = tempfile.mkstemp(
            dir=dist_dir, prefix=f".{SKILL_NAME}.zip.", suffix=".tmp"
        )
        os.close(fd)
        tmp_path = Path(tmp_name)
        try:
            with zipfile.ZipFile(
                tmp_path, "w", compression=zipfile.ZIP_DEFLATED
            ) as zf:
                for file_path in get_skill_disk_files(skill_dir):
                    rel = file_path.relative_to(skill_dir).as_posix()
                    zf.write(file_path, f"{SKILL_NAME}/{rel}")
            os.replace(tmp_path, zip_path)
        except Exception:
            if tmp_path.exists():
                tmp_path.unlink()
            raise

    disk_map: dict[str, tuple[int, str]] = {}
    disk_total_bytes = 0
    deep_entries: list[str] = []
    if skill_dir.is_dir():
        for file_path in get_skill_disk_files(skill_dir):
            rel = file_path.relative_to(skill_dir).as_posix()
            entry_key = f"{SKILL_NAME}/{rel}"
            data = file_path.read_bytes()
            disk_total_bytes += len(data)
            disk_map[entry_key] = (len(data), sha256_bytes(data))
            if (len(entry_key.split("/")) - 1) > MAX_PACKAGE_DEPTH:
                deep_entries.append(entry_key)

    has_root_skill_md = f"{SKILL_NAME}/SKILL.md" in disk_map
    file_count_ok = len(disk_map) <= MAX_PACKAGE_FILES
    depth_ok = len(deep_entries) == 0
    uncompressed_ok = disk_total_bytes < MAX_PACKAGE_BYTES
    pkg_ok = has_root_skill_md and file_count_ok and depth_ok and uncompressed_ok
    add_result(
        f"パッケージ制限 ({SKILL_NAME})",
        pkg_ok,
        f"ファイル数={len(disk_map)}/{MAX_PACKAGE_FILES}, 非圧縮合計={disk_total_bytes}バイト (<100MB), "
        f"深さ<={MAX_PACKAGE_DEPTH} ({depth_ok}), ルートSKILL.md={has_root_skill_md}",
    )

    if not zip_path.is_file():
        if args.check_only:
            add_result(
                f"ZIP 検証 ({SKILL_NAME}.zip)",
                True,
                "未生成（--check-only のためスキップ）",
            )
        else:
            add_result(f"ZIP 検証 ({SKILL_NAME}.zip)", False, "ZIP ファイルが存在しません")
    else:
        zip_map: dict[str, tuple[int, str]] = {}
        bad_entries: list[str] = []
        with zipfile.ZipFile(zip_path, "r") as zf:
            for info in zf.infolist():
                entry_name = info.filename
                if (
                    "\\" in entry_name
                    or re.search(rf"(^|/){re.escape(DOT_LOCAL)}(/|$)", entry_name)
                    or re.search(r"(^|/)__MACOSX(/|$)", entry_name)
                    or entry_name.endswith(".pyc")
                    or re.search(r"(^|/)(\.DS_Store|Thumbs\.db|desktop\.ini)$", entry_name)
                ):
                    bad_entries.append(entry_name)
                if entry_name.endswith("/"):
                    continue
                if (len(entry_name.split("/")) - 1) > MAX_PACKAGE_DEPTH:
                    bad_entries.append(entry_name)
                data = zf.read(entry_name)
                zip_map[entry_name] = (len(data), sha256_bytes(data))

        zip_file_bytes = zip_path.stat().st_size
        zip_size_ok = zip_file_bytes < MAX_PACKAGE_BYTES
        keys_match = sorted(disk_map.keys()) == sorted(zip_map.keys())
        mismatched = [
            k for k, v in disk_map.items() if k not in zip_map or zip_map[k] != v
        ]
        zip_ok = (
            (len(bad_entries) == 0)
            and keys_match
            and (len(mismatched) == 0)
            and zip_size_ok
        )
        detail = (
            f"{len(zip_map)} 件一致, ZIP={zip_file_bytes}バイト (<100MB, POSIX パス・不要ファイル混入なし)"
            if zip_ok
            else f"bad={len(bad_entries)}, keysMatch={keys_match}, zipSizeOk={zip_size_ok}, mismatch={', '.join(mismatched)}"
        )
        add_result(f"ZIP 検証 ({SKILL_NAME}.zip)", zip_ok, detail)

    # 3. 不要連携用語の非混入チェック
    legacy_hits: list[str] = []
    if skill_dir.is_dir():
        for file_path in get_skill_disk_files(skill_dir):
            txt = file_path.read_text(encoding="utf-8")
            for term in BANNED_LEGACY_TERMS:
                if term in txt:
                    legacy_hits.append(
                        f"{file_path.relative_to(repo_root).as_posix()}: {term}"
                    )
    add_result(
        "不要連携用語の非混入 (skills/hitokoto/)",
        len(legacy_hits) == 0,
        "ドライブ／Notebook 連携用語の混入なし"
        if not legacy_hits
        else f"検出: {'; '.join(legacy_hits)}",
    )

    # 4. 公開リンク切れ検証
    broken_links: list[str] = []
    total_links = 0
    for rel_md in ["README.md", "docs/hitokoto_guide.md"]:
        md_path = repo_root / rel_md
        if not md_path.is_file():
            broken_links.append(f"{rel_md}: ファイルが存在しません")
            continue
        md_text = md_path.read_text(encoding="utf-8")
        for m in re.finditer(r"\[[^\]]+\]\(([^)#\s]+)(?:#[^)]*)?\)", md_text):
            href = m.group(1)
            if re.match(r"^(https?|mailto|file):", href):
                continue
            total_links += 1
            target = (md_path.parent / href).resolve()
            if not target.exists():
                broken_links.append(f"{rel_md}: {href}")

    html_path = repo_root / "index.html"
    if html_path.is_file():
        html_text = html_path.read_text(encoding="utf-8")
        for m in re.finditer(r'(?:href|src)="([^"#]+)(?:#[^"]*)?"', html_text):
            href = m.group(1)
            if re.match(r"^(https?|mailto|javascript|data):", href):
                continue
            total_links += 1
            target = (html_path.parent / href).resolve()
            if not target.exists():
                broken_links.append(f"index.html: {href}")
    else:
        broken_links.append("index.html: ファイルが存在しません")

    add_result(
        "公開リンク検証",
        len(broken_links) == 0,
        f"計 {total_links} 件の相対リンクが正常（切れ 0 件）"
        if not broken_links
        else f"リンク切れ: {'; '.join(broken_links)}",
    )

    # 5. 非公開ファイル非リーク & AGENTS.md 規約チェック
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
    for dir_name in ["skills", "docs", "samples", "scripts", ".agents"]:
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
        "公開ファイル・スキル・サンプル・スクリプトに混入なし"
        if not leak_hits
        else f"検出: {', '.join(leak_hits)}",
    )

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

    mode_label = "CheckOnly" if args.check_only else "Build + Verify"
    print(f"RESULT: PASS ({mode_label})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
