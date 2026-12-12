#!/usr/bin/env python3
"""QA validator for Survive Your ANIME Ideas Luau sources, dictionary, and localization."""

from __future__ import annotations

import pathlib
import re
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "src"

EXPECTED_FRANCHISES = {
    "Jujutsu Kaisen",
    "Dragon Ball",
    "One Piece",
    "Naruto",
    "Attack on Titan",
    "Demon Slayer",
    "Bleach",
    "Black Clover",
    "Solo Leveling",
    "JoJo",
    "Chainsaw Man",
    "My Hero Academia",
    "Pokemon",
    "Anime Memes",
}


def normalize_alias(text: str) -> str:
    nfkd = unicodedata.normalize("NFKD", text)
    ascii_str = "".join(ch for ch in nfkd if not unicodedata.combining(ch))
    s = ascii_str.lower()
    s = re.sub(r"[^a-z0-9\s]", " ", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s


def audit_luau_files() -> list[str]:
    errors: list[str] = []
    luau_files = sorted(SRC.rglob("*.luau"))
    if not luau_files:
        errors.append("No .luau files found under src/")
        return errors

    for path in luau_files:
        rel = path.relative_to(ROOT)
        content = path.read_text(encoding="utf-8")
        lines = content.splitlines()
        if not lines or lines[0].strip() != "--!strict":
            errors.append(f"{rel}:1 missing '--!strict' header")
        strict_count = sum(1 for l in lines if l.strip() == "--!strict")
        if strict_count != 1:
            errors.append(f"{rel} has {strict_count} '--!strict' headers (expected exactly 1)")

        for idx, line in enumerate(lines, start=1):
            if re.search(r"--.*\b(TODO|FIXME|STUB)\b", line, re.IGNORECASE):
                errors.append(f"{rel}:{idx} contains forbidden TODO/FIXME/STUB comment: {line.strip()}")
            if idx > 1 and re.match(r"^\s*\(", line):
                prev = lines[idx - 2].strip()
                if prev.endswith(")") or prev.endswith("}") or re.match(r".*\w$", prev):
                    if not re.search(r"(return|=|\(|,|then|do|else|elseif|and|or|\.\.|\+)$", prev):
                        errors.append(f"{rel}:{idx} potential Luau ambiguous leading '(' after '{prev}'")
    return errors


def audit_dictionary() -> list[str]:
    errors: list[str] = []
    dict_path = SRC / "shared" / "Data" / "AnimeDictionary.luau"
    text = dict_path.read_text(encoding="utf-8")

    # Extract each word block between `Id = "..."` occurrences
    id_matches = list(re.finditer(r'Id\s*=\s*"([^"]+)"', text))
    if len(id_matches) < 68:
        errors.append(f"AnimeDictionary has {len(id_matches)} entries, expected >= 68")

    seen_ids: set[str] = set()
    seen_franchises: set[str] = set()
    alias_owner: dict[str, str] = {}

    for i, m in enumerate(id_matches):
        wid = m.group(1)
        if wid in seen_ids:
            errors.append(f"Duplicate word Id: {wid}")
        seen_ids.add(wid)

        start = m.start()
        end = id_matches[i + 1].start() if i + 1 < len(id_matches) else len(text)
        block = text[start:end]

        fr_m = re.search(r'Franchise\s*=\s*"([^"]+)"', block)
        if not fr_m:
            errors.append(f"{wid}: missing Franchise")
        else:
            seen_franchises.add(fr_m.group(1))

        for field in ("TitleEN", "TitlePT", "DescEN", "DescPT", "Category", "Rarity"):
            fm = re.search(rf'{field}\s*=\s*"([^"]+)"', block)
            if not fm or not fm.group(1).strip():
                errors.append(f"{wid}: missing or empty {field}")

        al_m = re.search(r"Aliases\s*=\s*\{([^}]+)\}", block, re.DOTALL)
        if not al_m:
            errors.append(f"{wid}: missing Aliases table")
            continue
        aliases = re.findall(r'"([^"]+)"', al_m.group(1))
        if not aliases:
            errors.append(f"{wid}: empty Aliases")
        for raw_alias in aliases:
            norm = normalize_alias(raw_alias)
            if not norm:
                errors.append(f"{wid}: alias '{raw_alias}' normalizes to empty string")
                continue
            if norm in alias_owner and alias_owner[norm] != wid:
                errors.append(f"Alias collision '{norm}' between {alias_owner[norm]} and {wid}")
            alias_owner[norm] = wid

    missing_franchises = EXPECTED_FRANCHISES - seen_franchises
    if missing_franchises:
        errors.append(f"Missing franchises in AnimeDictionary: {sorted(missing_franchises)}")

    print(
        f"[QA] AnimeDictionary: {len(id_matches)} words, "
        f"{len(seen_franchises)} franchises, {len(alias_owner)} unique normalized aliases."
    )
    return errors


def audit_strings() -> list[str]:
    errors: list[str] = []
    str_path = SRC / "shared" / "Localization" / "Strings.luau"
    text = str_path.read_text(encoding="utf-8")

    en_match = re.search(r"Strings\.EN\s*=\s*\{(.*?)\n\}", text, re.DOTALL)
    pt_match = re.search(r"Strings\.PT\s*=\s*\{(.*?)\n\}", text, re.DOTALL)
    if not en_match or not pt_match:
        errors.append("Could not parse Strings.EN / Strings.PT tables")
        return errors

    en_keys = set(re.findall(r"^\s*([A-Z0-9_a-z]+)\s*=", en_match.group(1), re.MULTILINE))
    pt_keys = set(re.findall(r"^\s*([A-Z0-9_a-z]+)\s*=", pt_match.group(1), re.MULTILINE))

    missing_pt = sorted(en_keys - pt_keys)
    missing_en = sorted(pt_keys - en_keys)
    if missing_pt:
        errors.append(f"Strings.PT missing keys: {missing_pt}")
    if missing_en:
        errors.append(f"Strings.EN missing keys: {missing_en}")

    print(f"[QA] Strings.luau: {len(en_keys)} EN keys, {len(pt_keys)} PT keys (100% parity={not missing_pt and not missing_en}).")
    return errors


def main() -> int:
    all_errors: list[str] = []
    all_errors.extend(audit_luau_files())
    all_errors.extend(audit_dictionary())
    all_errors.extend(audit_strings())

    if all_errors:
        print("[QA] FAILED with errors:")
        for e in all_errors:
            print("  -", e)
        return 1

    print("[QA] ALL CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
