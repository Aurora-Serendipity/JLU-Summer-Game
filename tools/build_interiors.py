"""Pure-Python native JIR3 interior room builder and validator.

Produces binary .jlu files directly loadable by game/interiors/geometry.gd
without Blender or third-party dependencies.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
import zlib
from pathlib import Path
from typing import Sequence

REPO = Path(__file__).resolve().parent.parent
INTERIORS_DIR = REPO / "game" / "interiors"
FINISHES = ("paint", "wood", "metal", "tile", "glow", "cloth", "glass", "seal")
REQUIRED_KEYS = ("groups", "views", "labels", "blocks", "door", "extra_exits", "fov")
MAX_UNCOMPRESSED_BYTES = 32 * 1024 * 1024
EYE_HEIGHT = 1.62
DOOR_REACH = 2.1

Vec3 = tuple[float, float, float]


def _srgb_channel_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _normalize_hex(hex_str: str) -> str:
    s = hex_str.strip().lstrip("#")
    if len(s) == 3:
        s = "".join(ch * 2 for ch in s)
    if len(s) not in (6, 8) or not all(ch in "0123456789abcdefABCDEF" for ch in s):
        raise ValueError(f"Invalid hex color: {hex_str!r}")
    return s.lower()


def srgb_hex_to_linear(hex_str: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    s = _normalize_hex(hex_str)
    r = int(s[0:2], 16) / 255.0
    g = int(s[2:4], 16) / 255.0
    b = int(s[4:6], 16) / 255.0
    a = int(s[6:8], 16) / 255.0 if len(s) == 8 else alpha
    return (
        _srgb_channel_to_linear(r),
        _srgb_channel_to_linear(g),
        _srgb_channel_to_linear(b),
        float(a),
    )


def transform_3x4(
    pos: Vec3,
    size: Vec3,
    rot_y: float = 0.0,
    rot_x: float = 0.0,
    rot_z: float = 0.0,
) -> tuple[float, ...]:
    """Return Godot MultiMesh row-major 3x4 Transform3D matching YXZ Euler order."""
    cy, sy = math.cos(rot_y), math.sin(rot_y)
    cx, sx = math.cos(rot_x), math.sin(rot_x)
    cz, sz = math.cos(rot_z), math.sin(rot_z)

    # Basis = R_y(rot_y) @ R_x(rot_x) @ R_z(rot_z) @ diag(size)
    m00 = (cy * cz + sy * sx * sz) * size[0]
    m01 = (-cy * sz + sy * sx * cz) * size[1]
    m02 = (sy * cx) * size[2]

    m10 = (cx * sz) * size[0]
    m11 = (cx * cz) * size[1]
    m12 = (-sx) * size[2]

    m20 = (-sy * cz + cy * sx * sz) * size[0]
    m21 = (sy * sz + cy * sx * cz) * size[1]
    m22 = (cy * cx) * size[2]

    tx, ty, tz = float(pos[0]), float(pos[1]), float(pos[2])
    return (m00, m01, m02, tx, m10, m11, m12, ty, m20, m21, m22, tz)


def _check_finite(values: Sequence[float], label: str) -> None:
    for v in values:
        if not math.isfinite(float(v)):
            raise ValueError(f"Non-finite value in {label}: {v!r}")


class RoomBuilder:
    """Accumulates MultiMesh geometry batches, colliders, labels, and exits."""

    def __init__(self, fov: float = 56.0) -> None:
        self._fov = float(fov)
        self._door: list[float] | None = None
        self._extra_exits: list[list[float]] = []
        self._views: list[list[list[float]]] = []
        self._blocks: list[list[float]] = []
        self._labels: list[list[object]] = []
        self._batches: dict[tuple[str, int], list[tuple[float, ...]]] = {}

    def _add_instance(
        self,
        finish: str,
        sides: int,
        pos: Vec3,
        size: Vec3,
        color: str | Sequence[float],
        rot_y: float = 0.0,
        rot_x: float = 0.0,
        rot_z: float = 0.0,
        alpha: float = 1.0,
    ) -> None:
        if finish not in FINISHES:
            raise ValueError(f"Unsupported finish {finish!r}; expected one of {FINISHES}")
        if sides != 0 and sides < 3:
            raise ValueError(f"Cylinder sides must be 0 (box/quad) or >= 3, got {sides}")
        xform = transform_3x4(pos, size, rot_y=rot_y, rot_x=rot_x, rot_z=rot_z)
        if isinstance(color, str):
            rgba = srgb_hex_to_linear(color, alpha=alpha)
        elif len(color) == 3:
            rgba = (float(color[0]), float(color[1]), float(color[2]), float(alpha))
        elif len(color) == 4:
            rgba = (float(color[0]), float(color[1]), float(color[2]), float(color[3]))
        else:
            raise ValueError(f"Invalid color value: {color!r}")
        entry = xform + rgba
        _check_finite(entry, f"batch({finish}, {sides})")
        self._batches.setdefault((finish, sides), []).append(entry)

    def box(
        self,
        pos: Vec3,
        size: Vec3,
        color: str | Sequence[float],
        finish: str = "paint",
        rot_y: float = 0.0,
        rot_x: float = 0.0,
        rot_z: float = 0.0,
        alpha: float = 1.0,
        collide: bool = False,
    ) -> "RoomBuilder":
        self._add_instance(finish, 0, pos, size, color, rot_y, rot_x, rot_z, alpha)
        if collide:
            self.collider(pos, size, rot_y=rot_y)
        return self

    def cyl(
        self,
        pos: Vec3,
        radius: float,
        height: float,
        color: str | Sequence[float],
        finish: str = "metal",
        sides: int = 16,
        rot_y: float = 0.0,
        rot_x: float = 0.0,
        rot_z: float = 0.0,
        alpha: float = 1.0,
        collide: bool = False,
    ) -> "RoomBuilder":
        diameter = radius * 2.0
        self._add_instance(
            finish, sides, pos, (diameter, height, diameter), color, rot_y, rot_x, rot_z, alpha
        )
        if collide:
            self.collider(pos, (diameter, height, diameter), rot_y=rot_y)
        return self

    def seal(
        self,
        pos: Vec3,
        diameter: float,
        color: str = "ffffff",
        rot_y: float = 0.0,
        alpha: float = 1.0,
    ) -> "RoomBuilder":
        self._add_instance("seal", 0, pos, (diameter, diameter, 1.0), color, rot_y=rot_y, alpha=alpha)
        return self

    def collider(self, pos: Vec3, size: Vec3, rot_y: float = 0.0) -> "RoomBuilder":
        block = [
            float(pos[0]),
            float(pos[1]),
            float(pos[2]),
            float(size[0]),
            float(size[1]),
            float(size[2]),
            float(rot_y),
        ]
        _check_finite(block, "collider")
        self._blocks.append(block)
        return self

    def floor_slab(
        self,
        width: float,
        depth: float,
        color: str,
        finish: str = "tile",
        thickness: float = 0.18,
        y: float = 0.0,
        center_x: float = 0.0,
        center_z: float = 0.0,
        collide: bool = True,
    ) -> "RoomBuilder":
        return self.box(
            (center_x, y - thickness * 0.5, center_z),
            (width, thickness, depth),
            color,
            finish=finish,
            collide=collide,
        )

    def wall(
        self,
        start: tuple[float, float],
        end: tuple[float, float],
        height: float,
        thickness: float = 0.18,
        color: str = "e6e2da",
        finish: str = "paint",
        base_y: float = 0.0,
        collide: bool = True,
    ) -> "RoomBuilder":
        dx = end[0] - start[0]
        dz = end[1] - start[1]
        length = math.hypot(dx, dz)
        if length <= 1e-6:
            raise ValueError("Wall length must be positive")
        cx = (start[0] + end[0]) * 0.5
        cz = (start[1] + end[1]) * 0.5
        rot_y = -math.atan2(dz, dx)
        return self.box(
            (cx, base_y + height * 0.5, cz),
            (length, height, thickness),
            color,
            finish=finish,
            rot_y=rot_y,
            collide=collide,
        )

    def room_shell(
        self,
        width: float,
        depth: float,
        height: float,
        floor_color: str = "8c8a84",
        wall_color: str = "d8d3c8",
        ceiling_color: str = "e8e5df",
        floor_finish: str = "tile",
        wall_finish: str = "paint",
        wall_thickness: float = 0.18,
        floor_thickness: float = 0.18,
    ) -> "RoomBuilder":
        hw = width * 0.5
        hd = depth * 0.5
        t = wall_thickness
        self.floor_slab(width + 2.0 * t, depth + 2.0 * t, floor_color, finish=floor_finish, thickness=floor_thickness)
        # Ceiling slab (bottom face at y = height)
        self.box(
            (0.0, height + floor_thickness * 0.5, 0.0),
            (width + 2.0 * t, floor_thickness, depth + 2.0 * t),
            ceiling_color,
            finish="paint",
            collide=True,
        )
        # Four enclosing walls with inner faces at +-hw and +-hd
        self.wall((-hw - t, -hd - t * 0.5), (hw + t, -hd - t * 0.5), height, t, wall_color, wall_finish)
        self.wall((-hw - t, hd + t * 0.5), (hw + t, hd + t * 0.5), height, t, wall_color, wall_finish)
        self.wall((-hw - t * 0.5, -hd), (-hw - t * 0.5, hd), height, t, wall_color, wall_finish)
        self.wall((hw + t * 0.5, -hd), (hw + t * 0.5, hd), height, t, wall_color, wall_finish)
        return self

    def label(
        self,
        text: str,
        pos: Vec3,
        height_m: float = 0.18,
        color: str = "202020",
        rot_y: float = 0.0,
    ) -> "RoomBuilder":
        hex6 = _normalize_hex(color)[:6]
        _check_finite([pos[0], pos[1], pos[2], height_m, rot_y], f"label({text!r})")
        self._labels.append([str(text), float(pos[0]), float(pos[1]), float(pos[2]), float(height_m), hex6, float(rot_y)])
        return self

    def clock(self, pos: Vec3, height_m: float = 0.14, color: str = "ff5533", rot_y: float = 0.0) -> "RoomBuilder":
        return self.label("00:00:00", pos, height_m=height_m, color=color, rot_y=rot_y)

    def set_door(self, pos: Vec3) -> "RoomBuilder":
        _check_finite(pos, "door")
        self._door = [float(pos[0]), float(pos[1]), float(pos[2])]
        return self

    def add_exit(self, pos: Vec3) -> "RoomBuilder":
        _check_finite(pos, "extra_exit")
        self._extra_exits.append([float(pos[0]), float(pos[1]), float(pos[2])])
        return self

    def add_view(self, eye: Vec3, aim: Vec3) -> "RoomBuilder":
        _check_finite(eye, "view.eye")
        _check_finite(aim, "view.aim")
        self._views.append(
            [[float(eye[0]), float(eye[1]), float(eye[2])], [float(aim[0]), float(aim[1]), float(aim[2])]]
        )
        return self

    def set_fov(self, fov: float) -> "RoomBuilder":
        if not math.isfinite(fov) or not (20.0 <= fov <= 110.0):
            raise ValueError(f"Invalid FOV: {fov}")
        self._fov = float(fov)
        return self

    def validate(self) -> None:
        if len(self._views) < 3:
            raise ValueError(f"At least 3 views required, got {len(self._views)}")
        if self._door is None:
            raise ValueError("Door position must be set")
        if not self._blocks:
            raise ValueError("At least 1 collider block is required")
        if not self._batches:
            raise ValueError("Room contains no geometry instances")
        eye = self._views[0][0]
        spawn = (eye[0], eye[1] - EYE_HEIGHT, eye[2])
        dist = math.sqrt(sum((spawn[i] - self._door[i]) ** 2 for i in range(3)))
        if dist >= DOOR_REACH:
            raise ValueError(
                f"Spawn {spawn} is {dist:.3f}m from door {self._door}; must be < {DOOR_REACH}m"
            )
        for finish, _ in self._batches:
            if finish not in FINISHES:
                raise ValueError(f"Invalid finish: {finish!r}")

    def to_bytes(self) -> bytes:
        self.validate()
        groups: list[list[object]] = []
        payload_chunks: list[bytes] = []
        for (finish, sides), entries in self._batches.items():
            groups.append([finish, sides, len(entries)])
            for entry in entries:
                payload_chunks.append(struct.pack("<16f", *entry))
        header = {
            "views": self._views,
            "fov": self._fov,
            "door": self._door,
            "extra_exits": self._extra_exits,
            "blocks": self._blocks,
            "labels": self._labels,
            "groups": groups,
        }
        header_bytes = json.dumps(header, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        raw = header_bytes + b"\n" + b"".join(payload_chunks)
        if len(raw) > MAX_UNCOMPRESSED_BYTES:
            raise ValueError(f"Uncompressed room exceeds {MAX_UNCOMPRESSED_BYTES} bytes: {len(raw)}")
        return b"JIR3" + struct.pack("<I", len(raw)) + zlib.compress(raw, 9)

    def write(self, path: str | Path) -> Path:
        target = Path(path)
        blob = self.to_bytes()
        target.parent.mkdir(parents=True, exist_ok=True)
        tmp = target.with_suffix(target.suffix + ".tmp")
        try:
            tmp.write_bytes(blob)
            os.replace(tmp, target)
        finally:
            if tmp.exists():
                tmp.unlink()
        return target


def validate_jir3_file(path: Path) -> dict:
    blob = path.read_bytes()
    if len(blob) < 8 or blob[:4] != b"JIR3":
        raise ValueError(f"{path}: invalid JIR3 magic")
    expected_size = struct.unpack("<I", blob[4:8])[0]
    if expected_size > MAX_UNCOMPRESSED_BYTES:
        raise ValueError(f"{path}: uncompressed size {expected_size} exceeds limit")
    raw = zlib.decompress(blob[8:])
    if len(raw) != expected_size:
        raise ValueError(f"{path}: size mismatch (header {expected_size}, actual {len(raw)})")
    cursor = raw.find(b"\n") + 1
    if cursor < 2:
        raise ValueError(f"{path}: missing JSON header newline delimiter")
    header = json.loads(raw[:cursor].decode("utf-8"))
    if not isinstance(header, dict) or not all(key in header for key in REQUIRED_KEYS):
        missing = [key for key in REQUIRED_KEYS if not isinstance(header, dict) or key not in header]
        raise ValueError(f"{path}: missing header keys: {missing}")
    if len(header["views"]) < 3:
        raise ValueError(f"{path}: expected >= 3 views, got {len(header['views'])}")
    _check_finite(header["door"], f"{path}:door")
    for idx, ex in enumerate(header["extra_exits"]):
        _check_finite(ex, f"{path}:extra_exits[{idx}]")
    for idx, view in enumerate(header["views"]):
        _check_finite(view[0], f"{path}:views[{idx}].eye")
        _check_finite(view[1], f"{path}:views[{idx}].aim")
    for idx, block in enumerate(header["blocks"]):
        _check_finite(block, f"{path}:blocks[{idx}]")
    for idx, tag in enumerate(header["labels"]):
        _check_finite([tag[1], tag[2], tag[3], tag[4], tag[6]], f"{path}:labels[{idx}]")

    pos = cursor
    total_instances = 0
    for row in header["groups"]:
        finish, sides, count = row[0], int(row[1]), int(row[2])
        if finish not in FINISHES:
            raise ValueError(f"{path}: invalid finish {finish!r}")
        if sides != 0 and sides < 3:
            raise ValueError(f"{path}: invalid sides {sides}")
        if count < 0:
            raise ValueError(f"{path}: negative instance count {count}")
        end = pos + count * 64
        if end > expected_size:
            raise ValueError(f"{path}: group {row} overflows buffer")
        for inst in struct.iter_unpack("<16f", raw[pos:end]):
            _check_finite(inst, f"{path}:group({finish},{sides})")
        pos = end
        total_instances += count

    if pos != expected_size:
        raise ValueError(f"{path}: trailing bytes (parsed {pos}, expected {expected_size})")

    return {
        "path": str(path),
        "bytes": len(blob),
        "raw_bytes": expected_size,
        "views": len(header["views"]),
        "blocks": len(header["blocks"]),
        "labels": len(header["labels"]),
        "groups": len(header["groups"]),
        "instances": total_instances,
        "door": header["door"],
        "extra_exits": len(header["extra_exits"]),
        "fov": header["fov"],
    }


def build_selftest_room() -> RoomBuilder:
    room = RoomBuilder(fov=56.0)
    room.room_shell(width=6.0, depth=8.0, height=3.2)
    room.set_door((0.0, 0.0, -3.55))
    room.add_view((0.0, 1.62, -3.15), (0.0, 1.25, 2.2))
    room.add_view((-2.2, 1.62, 2.8), (1.0, 1.1, -1.5))
    room.add_view((2.2, 1.62, 2.8), (-1.0, 1.1, -1.5))

    # Desk and legs
    room.box((0.0, 0.74, 1.6), (1.8, 0.06, 0.85), "7c5c3e", finish="wood", collide=True)
    for lx in (-0.82, 0.82):
        for lz in (1.25, 1.95):
            room.box((lx, 0.355, lz), (0.05, 0.71, 0.05), "34383d", finish="metal")

    # Chair
    room.box((0.0, 0.46, 0.75), (0.48, 0.06, 0.46), "2f4a67", finish="cloth", collide=True)
    room.box((0.0, 0.74, 0.54), (0.48, 0.52, 0.05), "2f4a67", finish="cloth")
    for lx in (-0.2, 0.2):
        for lz in (0.55, 0.95):
            room.box((lx, 0.215, lz), (0.035, 0.43, 0.035), "34383d", finish="metal")

    # Ceiling glow strip
    room.box((0.0, 3.16, 0.0), (0.35, 0.04, 4.6), "fff2d8", finish="glow")

    # Cylindrical structural pillar
    room.cyl((-2.2, 1.6, 0.2), 0.22, 3.2, "c8c4bc", finish="paint", sides=16, collide=True)

    # Glass partition near east side
    room.box((1.95, 1.25, 1.6), (0.04, 2.5, 2.2), "b8d8e8", finish="glass", alpha=0.22, collide=True)

    # Wall plaque and live clock on south wall (facing -Z toward spawn)
    room.label("PHASE 0 LAB", (0.0, 2.15, 3.98), height_m=0.22, color="1c3654", rot_y=math.pi)
    room.clock((0.0, 2.65, 3.98), height_m=0.18, color="ff5533", rot_y=math.pi)
    return room


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Build or validate JIR3 interior rooms.")
    parser.add_argument("--verify-all", action="store_true", help="Validate all JIR3 files in game/interiors/.")
    parser.add_argument("--inspect", help="Inspect and validate a single JIR3 .jlu file.")
    parser.add_argument("--self-test", help="Build a furnished test room to the given .jlu path and validate it.")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    if not (args.verify_all or args.inspect or args.self_test):
        print("Specify one of --verify-all, --inspect <path>, or --self-test <out_path>.", file=sys.stderr)
        return 2

    if args.verify_all:
        count = 0
        for path in sorted(INTERIORS_DIR.glob("*.jlu")):
            if path.read_bytes()[:4] != b"JIR3":
                continue
            info = validate_jir3_file(path)
            print(
                f"[OK] {path.name}: {info['bytes']} B, {info['views']} views, "
                f"{info['blocks']} blocks, {info['labels']} labels, "
                f"{info['groups']} groups ({info['instances']} inst)"
            )
            count += 1
        print(f"Verified {count} JIR3 rooms.")

    if args.inspect:
        info = validate_jir3_file(Path(args.inspect))
        print(json.dumps(info, ensure_ascii=False, indent=2))

    if args.self_test:
        out_path = Path(args.self_test)
        build_selftest_room().write(out_path)
        info = validate_jir3_file(out_path)
        print(
            f"[OK] self-test built {out_path} ({info['bytes']} B, "
            f"{info['groups']} groups, {info['instances']} inst, {info['blocks']} blocks)"
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
