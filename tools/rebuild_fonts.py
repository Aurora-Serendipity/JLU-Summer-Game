"""Cross-platform UTF-8 font subsetter for JLU-Summer-Game.

Rebuilds game/ui/han.ttf (Noto Sans SC instantiated at wght=600) and
game/ui/folio/pen.ttf (Ma Shan Zheng brush face) from the characters currently
referenced in GDScript files, JSON files, and JIR3 interior room labels.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import zlib
from pathlib import Path
from typing import Iterable

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

REPO = Path(__file__).resolve().parent.parent
GAME_DIR = REPO / "game"
DEFAULT_HAN_OUT = GAME_DIR / "ui" / "han.ttf"
DEFAULT_PEN_OUT = GAME_DIR / "ui" / "folio" / "pen.ttf"
DEFAULT_PEN_SRC = REPO / "tools" / "typeface" / "MaShanZheng-Regular.ttf"
HAN_CANDIDATES = (
    REPO / "qa" / "noto.ttf",
    Path(r"C:\Windows\Fonts\NotoSansSC-VF.ttf"),
    Path(r"C:\Windows\Fonts\NotoSansCJK-VF.ttf"),
)


def find_han_source(explicit: str | None) -> Path:
    if explicit:
        path = Path(explicit)
        if not path.is_file():
            raise FileNotFoundError(f"Source font not found: {path}")
        return path
    for candidate in HAN_CANDIDATES:
        if candidate.is_file():
            return candidate
    searched = ", ".join(str(p) for p in HAN_CANDIDATES)
    raise FileNotFoundError(f"No Noto Sans SC source font found. Searched: {searched}")


def collect_han_text() -> str:
    chunks: list[str] = ["".join(chr(code) for code in range(32, 127))]
    for ext in ("*.gd", "*.json"):
        for path in sorted(GAME_DIR.rglob(ext)):
            chunks.append(path.read_text(encoding="utf-8"))
    interiors_dir = GAME_DIR / "interiors"
    if interiors_dir.is_dir():
        for room in sorted(interiors_dir.glob("*.jlu")):
            data = room.read_bytes()
            if data[:4] == b"JIR3" and len(data) >= 8:
                raw = zlib.decompress(data[8:])
                header = json.loads(raw.split(b"\n", 1)[0].decode("utf-8"))
                for label in header.get("labels", []):
                    if label:
                        chunks.append(str(label[0]))
    return "".join(chunks)


def collect_pen_text() -> str:
    folio_dir = GAME_DIR / "ui" / "folio"
    if not folio_dir.is_dir():
        return ""
    return "".join(
        path.read_text(encoding="utf-8") for path in sorted(folio_dir.rglob("*.gd"))
    )


def printable_chars(text: str) -> set[int]:
    return {ord(ch) for ch in text if ord(ch) >= 32}


def check_coverage(target_path: Path, source_path: Path, chars: Iterable[int], name: str) -> int:
    if not target_path.is_file():
        print(f"[MISS] {name}: target font missing: {target_path}", file=sys.stderr)
        return 1
    with TTFont(source_path, recalcTimestamp=False) as src:
        src_cmap = src.getBestCmap() or {}
    with TTFont(target_path, recalcTimestamp=False) as dst:
        dst_cmap = dst.getBestCmap() or {}
    required = {cp for cp in chars if cp in src_cmap}
    missing = sorted(required - dst_cmap.keys())
    if missing:
        sample = "".join(chr(cp) for cp in missing[:40])
        codes = ", ".join(f"U+{cp:04X}" for cp in missing[:12])
        print(
            f"[FAIL] {name}: {len(missing)}/{len(required)} missing glyphs in {target_path}: "
            f"{sample!r} ({codes})",
            file=sys.stderr,
        )
        return 1
    print(f"[OK]   {name}: {len(required)}/{len(required)} glyphs covered ({target_path})")
    return 0


def build_subset(
    source_path: Path,
    out_path: Path,
    text: str,
    name: str,
    instantiate_wght: int | None = None,
) -> int:
    chars = printable_chars(text)
    with TTFont(source_path, recalcTimestamp=False) as font:
        src_cmap = font.getBestCmap() or {}
        required = {cp for cp in chars if cp in src_cmap}
        skipped = len(chars - src_cmap.keys())
        ss = subset.Subsetter()
        ss.populate(text="".join(chr(cp) for cp in sorted(chars)))
        ss.subset(font)
        if instantiate_wght is not None and "fvar" in font:
            axes = {axis.axisTag for axis in font["fvar"].axes}
            if "wght" in axes:
                instantiateVariableFont(font, {"wght": instantiate_wght}, inplace=True)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        tmp_path = out_path.with_suffix(out_path.suffix + ".tmp")
        try:
            font.save(tmp_path)
            os.replace(tmp_path, out_path)
        finally:
            if tmp_path.exists():
                tmp_path.unlink()

    with TTFont(out_path, recalcTimestamp=False) as written:
        dst_cmap = written.getBestCmap() or {}
        glyph_count = len(written.getGlyphOrder())
    missing = sorted(required - dst_cmap.keys())
    size_kb = out_path.stat().st_size / 1024.0
    if missing:
        sample = "".join(chr(cp) for cp in missing[:40])
        print(
            f"[FAIL] {name}: post-write check missed {len(missing)} glyphs: {sample!r}",
            file=sys.stderr,
        )
        return 1
    print(
        f"[OK]   {name}: wrote {out_path} ({glyph_count} glyphs, {len(required)} codepoints, "
        f"{size_kb:.1f} KiB, {skipped} chars not in source)"
    )
    return 0


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Rebuild or verify JLU-Summer-Game font subsets.")
    parser.add_argument("--font", help="Path to Noto Sans SC variable/static source TTF.")
    parser.add_argument(
        "--out-dir",
        help="Optional directory to write han.ttf and pen.ttf instead of overwriting game/ui/.",
    )
    parser.add_argument(
        "--check-only",
        action="store_true",
        help="Verify existing game/ui/han.ttf and game/ui/folio/pen.ttf without writing.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print required character counts without writing any font files.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    han_src = find_han_source(args.font)
    pen_src = DEFAULT_PEN_SRC
    if not pen_src.is_file():
        raise FileNotFoundError(f"Brush source font not found: {pen_src}")

    han_text = collect_han_text()
    pen_text = collect_pen_text()
    han_chars = printable_chars(han_text)
    pen_chars = printable_chars(pen_text)

    if args.dry_run:
        print(f"han source: {han_src}")
        print(f"han printable unique chars: {len(han_chars)}")
        print(f"pen source: {pen_src}")
        print(f"pen printable unique chars: {len(pen_chars)}")
        return 0

    if args.check_only:
        rc = 0
        rc |= check_coverage(DEFAULT_HAN_OUT, han_src, han_chars, "han.ttf")
        rc |= check_coverage(DEFAULT_PEN_OUT, pen_src, pen_chars, "folio/pen.ttf")
        return rc

    if args.out_dir:
        out_dir = Path(args.out_dir)
        han_out = out_dir / "han.ttf"
        pen_out = out_dir / "pen.ttf"
    else:
        han_out = DEFAULT_HAN_OUT
        pen_out = DEFAULT_PEN_OUT

    rc = 0
    rc |= build_subset(han_src, han_out, han_text, "han.ttf", instantiate_wght=600)
    rc |= build_subset(pen_src, pen_out, pen_text, "folio/pen.ttf", instantiate_wght=None)
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
