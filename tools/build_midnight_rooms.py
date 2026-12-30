"""Generate the 4 atmospheric JIR3 indoor horror scenes for 《吉大午夜怪谈》:
1. radio_studio.jlu  - 鼎新旧校广播站机房
2. archive_b1.jlu    - 中心图书馆 B1 密集书库
3. loop_hall.jlu     - 第三教学楼 23:47 异常循环走廊 (Exit-8 style)
4. lab_b1.jlu        - 唐敖庆地下旧仪器室
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from build_interiors import INTERIORS_DIR, RoomBuilder, validate_jir3_file


def build_radio_studio() -> RoomBuilder:
    """鼎新旧校广播站机房 (10m x 12m x 3.4m)."""
    r = RoomBuilder(fov=58.0)
    r.room_shell(
        width=10.0,
        depth=12.0,
        height=3.4,
        floor_color="383b42",
        wall_color="2b2f38",
        ceiling_color="20232b",
        floor_finish="tile",
        wall_finish="paint",
    )
    r.set_door((0.0, 0.0, 5.45))
    r.add_view((0.0, 1.62, 4.95), (0.0, 1.32, -3.5))
    r.add_view((-3.2, 1.62, 3.8), (1.0, 1.25, -2.5))
    r.add_view((3.2, 1.62, 3.8), (-1.0, 1.25, -2.5))

    # Acoustic foam panels along West and East walls
    for z in (-4.4, -2.4, -0.4, 1.6, 3.6):
        col = "3c262c" if z in (-2.4, 1.6) else "242830"
        r.box((-4.94, 1.75, z), (0.09, 2.1, 1.55), col, finish="cloth")
        r.box((4.94, 1.75, z), (0.09, 2.1, 1.55), col, finish="cloth")

    # Blackout curtains along North wall behind vocal booth
    for x in (-4.0, -2.4, -0.8, 0.8, 2.4, 4.0):
        r.box((x, 1.68, -5.88), (1.42, 3.3, 0.12), "1c1f28", finish="cloth")

    # Glass vocal booth partition at z = -3.2 (with doorway frame)
    r.box((-2.8, 1.55, -3.2), (4.4, 2.7, 0.08), "9fc4d6", finish="glass", alpha=0.22, collide=True)
    r.box((2.8, 1.55, -3.2), (4.4, 2.7, 0.08), "9fc4d6", finish="glass", alpha=0.22, collide=True)
    r.box((0.0, 2.95, -3.2), (10.0, 0.55, 0.16), "22262e", finish="metal")
    r.box((0.0, 0.36, -3.2), (10.0, 0.72, 0.16), "2a2e38", finish="paint", collide=True)
    for px in (-4.9, -0.68, 0.68, 4.9):
        r.box((px, 1.7, -3.2), (0.14, 3.4, 0.16), "30353f", finish="metal")

    # Inside vocal booth: standing microphone & stool
    r.cyl((0.0, 0.02, -4.65), 0.18, 0.04, "2c3038", finish="metal", collide=False)
    r.cyl((0.0, 0.72, -4.65), 0.02, 1.4, "3b414c", finish="metal")
    r.cyl((0.0, 1.44, -4.58), 0.055, 0.16, "1a1d22", finish="metal", rot_x=0.35)
    r.cyl((0.9, 0.34, -4.7), 0.20, 0.68, "4a3a30", finish="wood")

    # Central control-room mixing console desk (generous aisles at x = +-2.4m)
    r.box((0.0, 0.76, -0.2), (3.0, 0.10, 1.15), "4b3628", finish="wood", collide=True)
    r.box((-1.32, 0.38, -0.2), (0.12, 0.76, 1.02), "282c34", finish="metal")
    r.box((1.32, 0.38, -0.2), (0.12, 0.76, 1.02), "282c34", finish="metal")
    # Slanted mixer deck + faders + glowing VU meters
    r.box((0.0, 0.90, -0.28), (2.45, 0.12, 0.62), "22262e", finish="metal", rot_x=0.22)
    for i in range(10):
        fx = -1.0 + i * 0.22
        r.box((fx, 0.97, -0.18), (0.04, 0.05, 0.18), "aeb8c4" if i % 2 == 0 else "d45a4a", finish="metal", rot_x=0.22)
        meter_col = "5ef2a8" if i < 6 else ("ffbf52" if i < 8 else "ff4d4d")
        r.box((fx, 1.05, -0.52), (0.11, 0.14, 0.03), meter_col, finish="glow")
    # Dual console desk lamps / mics
    for mx in (-1.05, 1.05):
        r.cyl((mx, 0.92, -0.60), 0.03, 0.24, "333944", finish="metal", rot_x=0.25)
    # Operator swivel chair (pushed cleanly back toward z = 0.85)
    r.box((0.0, 0.46, 0.92), (0.54, 0.08, 0.50), "3b2a2f", finish="cloth", collide=True)
    r.box((0.0, 0.78, 1.15), (0.52, 0.58, 0.07), "3b2a2f", finish="cloth")
    r.cyl((0.0, 0.22, 0.92), 0.05, 0.42, "2a2e36", finish="metal")

    # Twin steel reel-to-reel tape racks on West and East sides
    for sx in (-3.65, 3.65):
        r.box((sx, 1.18, -1.8), (0.85, 2.36, 1.35), "262b33", finish="metal", collide=True)
        # Dual magnetic tape reels facing inward
        inward_x = sx + (0.45 if sx < 0 else -0.45)
        for rz in (-2.12, -1.48):
            r.cyl((inward_x, 1.65, rz), 0.24, 0.06, "b8c2cc", finish="metal", sides=20, rot_z=math.pi * 0.5)
            r.cyl((inward_x + (0.035 if sx < 0 else -0.035), 1.65, rz), 0.11, 0.04, "191b20", finish="metal", sides=14, rot_z=math.pi * 0.5)
        r.box((inward_x, 1.12, -1.8), (0.04, 0.10, 0.34), "ff3d3d", finish="glow")
        r.box((inward_x, 0.95, -1.8), (0.04, 0.06, 0.22), "52f09a", finish="glow")

    # Glowing ON AIR sign + plaque + clock facing +Z (toward spawn)
    r.box((0.0, 2.52, -3.10), (1.72, 0.36, 0.10), "c82b2b", finish="glow")
    r.label("ON AIR · 94.7 MHz", (0.0, 2.52, -3.03), height_m=0.16, color="fff4ec", rot_y=0.0)
    r.label("吉林大学广播台 · 1998", (0.0, 2.98, -3.08), height_m=0.14, color="cfd8e0", rot_y=0.0)
    r.clock((0.0, 2.16, -3.08), height_m=0.14, color="ff4b4b", rot_y=0.0)

    # Subtle south exit plaque (facing -Z toward room center)
    r.box((0.0, 2.38, 5.92), (1.1, 0.26, 0.06), "b83232", finish="glow")
    r.label("安全出口", (0.0, 2.38, 5.87), height_m=0.14, color="fff2eb", rot_y=math.pi)

    # Overhead dim fluorescent light strips
    for z in (-2.0, 2.2):
        r.box((0.0, 3.35, z), (2.4, 0.05, 0.24), "b8cce0", finish="glow")
    return r


def build_archive_b1() -> RoomBuilder:
    """中心图书馆 B1 密集书库 (12m x 18m x 3.2m)."""
    r = RoomBuilder(fov=58.0)
    r.room_shell(
        width=12.0,
        depth=18.0,
        height=3.2,
        floor_color="3a3e42",
        wall_color="3e4246",
        ceiling_color="2b2f33",
        floor_finish="tile",
        wall_finish="paint",
    )
    r.set_door((0.0, 0.0, 8.45))
    r.add_view((0.0, 1.62, 7.95), (0.0, 1.42, -7.5))
    r.add_view((-4.6, 1.62, 6.2), (1.2, 1.35, -3.0))
    r.add_view((0.0, 1.62, -5.8), (0.0, 1.4, 6.0))

    # Central steel rails embedded in concrete floor
    for rx in (-4.4, -2.1, 2.1, 4.4):
        r.box((rx, 0.015, -0.5), (0.08, 0.03, 14.5), "6b727a", finish="metal")

    # 6 tall compact steel book stacks leaving a wide 2.7m center aisle (x in [-1.35, 1.35])
    row_specs = (
        (-5.2, "B1-A 1986–1992"),
        (-0.8, "B1-B 1993–1998"),
        (3.6, "B1-C 校报合订本"),
    )
    book_colors = ("5c3434", "344a5c", "584a30", "3d523d", "4b3d59", "695238")
    for z, tag_text in row_specs:
        for side in (-1.0, 1.0):
            cx = side * 3.32
            # Main steel frame body
            r.box((cx, 1.25, z), (3.85, 2.50, 0.92), "434a52", finish="metal", collide=True)
            # Shelves with bound books on both front & back faces
            for sy in (0.48, 0.98, 1.48, 1.98):
                for face_z in (z - 0.44, z + 0.44):
                    for bi in range(6):
                        bx = cx - 1.55 + bi * 0.62
                        col = book_colors[(bi + int(sy * 3) + (0 if side < 0 else 2)) % len(book_colors)]
                        r.box((bx, sy + 0.14, face_z), (0.46, 0.28, 0.12), col, finish="cloth")
            # End-cap hand crank wheel facing central aisle
            end_x = side * 1.35
            r.cyl((end_x, 1.15, z), 0.18, 0.06, "8a949e", finish="metal", sides=14, rot_z=math.pi * 0.5)
            # Brass row label facing central aisle
            lbl_rot = math.pi * 0.5 if side < 0 else -math.pi * 0.5
            r.label(tag_text, (end_x + (-side * 0.04), 2.12, z), height_m=0.13, color="ffcb75", rot_y=lbl_rot)

    # Card catalog cabinet + banker lamp at southwest corner
    r.box((-3.8, 0.85, 6.4), (1.8, 1.70, 0.72), "5e422e", finish="wood", collide=True)
    r.box((-3.8, 1.82, 6.4), (0.28, 0.14, 0.24), "52e088", finish="glow")
    r.label("旧借阅卡片柜", (-3.8, 2.08, 6.4), height_m=0.13, color="ffd488", rot_y=math.pi)

    # Rear archive inspection desk at north end
    r.box((0.0, 0.75, -7.6), (2.2, 0.08, 0.96), "543d2c", finish="wood", collide=True)
    for lx in (-0.98, 0.98):
        for lz in (-7.22, -7.98):
            r.box((lx, 0.36, lz), (0.06, 0.72, 0.06), "2e3338", finish="metal")
    r.box((-0.65, 0.96, -7.75), (0.24, 0.14, 0.20), "52e088", finish="glow")

    # Warning plaque on North wall facing +Z
    r.label("B1 密集书库 · 严禁断电单人入内", (0.0, 2.42, -8.92), height_m=0.17, color="ff5e5e", rot_y=0.0)
    r.box((0.0, 2.86, -8.90), (0.68, 0.18, 0.08), "d63636", finish="glow")

    # Overhead pipes & cable tray + dim strip lights
    for px in (-2.6, 2.6):
        r.cyl((px, 2.98, 0.0), 0.08, 17.5, "515861", finish="metal", sides=10, rot_x=math.pi * 0.5)
    for lz in (-5.4, 0.0, 5.4):
        r.box((0.0, 3.15, lz), (0.28, 0.05, 2.2), "b2c6da", finish="glow")

    # South exit glow sign facing -Z
    r.box((0.0, 2.42, 8.92), (1.15, 0.26, 0.06), "c83232", finish="glow")
    r.label("安全出口", (0.0, 2.42, 8.87), height_m=0.14, color="fff2eb", rot_y=math.pi)
    return r


def build_loop_hall() -> RoomBuilder:
    """第三教学楼 23:47 异常循环走廊 (5.4m x 34.0m x 3.3m, Exit-8 corridor)."""
    r = RoomBuilder(fov=60.0)
    r.room_shell(
        width=5.4,
        depth=34.0,
        height=3.3,
        floor_color="4d5055",
        wall_color="767b80",
        ceiling_color="5e6368",
        floor_finish="tile",
        wall_finish="paint",
    )
    r.set_door((0.0, 0.0, 16.2))
    r.add_exit((0.0, 0.0, -16.2))
    r.add_view((0.0, 1.62, 15.6), (0.0, 1.48, -14.0))
    r.add_view((0.0, 1.62, 0.0), (0.0, 1.48, -15.0))
    r.add_view((0.0, 1.62, -14.8), (0.0, 1.48, 15.0))

    # Central dark terrazzo runner strip (purely decorative, flush)
    r.box((0.0, 0.008, 0.0), (2.2, 0.014, 33.4), "3b3e44", finish="tile")

    # Dark lower dado wainscot along both corridor walls
    for sx in (-2.67, 2.67):
        r.box((sx, 0.60, 0.0), (0.04, 1.20, 33.8), "485256", finish="paint")

    # 4 pairs of classroom doors (3101 - 3104) with frames & transom glass
    door_zs = (10.0, 3.0, -4.0, -11.0)
    for idx, dz in enumerate(door_zs):
        room_num = f"310{idx + 1}"
        for side in (-1.0, 1.0):
            wx = side * 2.65
            r.box((wx, 1.15, dz), (0.08, 2.30, 1.16), "5b412e", finish="wood")
            r.box((wx + (-side * 0.03), 1.02, dz), (0.05, 1.98, 0.96), "453224", finish="wood")
            # Frosted transom glass above door
            r.box((wx + (-side * 0.04), 2.15, dz), (0.04, 0.34, 0.96), "a8c2ce", finish="glass", alpha=0.35)
            # Brass handle
            r.box((wx + (-side * 0.08), 0.98, dz + 0.36), (0.06, 0.06, 0.14), "cfa856", finish="metal")
            # Classroom number plaque facing inward
            lbl_rot = math.pi * 0.5 if side < 0 else -math.pi * 0.5
            r.label(room_num, (wx + (-side * 0.08), 2.48, dz), height_m=0.16, color="eef2f4", rot_y=lbl_rot)

    # Notice boards on East wall
    for nz in (-7.5, 6.5):
        r.box((2.64, 1.68, nz), (0.06, 1.05, 1.85), "4f3c2d", finish="wood")
        r.box((2.60, 1.68, nz), (0.04, 0.88, 1.68), "b9b4a8", finish="cloth")

    # Red fire hydrant box on West wall (z = 4.0)
    r.box((-2.62, 1.18, 4.0), (0.16, 0.86, 0.64), "9e2b2b", finish="metal")

    # Ceiling fluorescent troffers
    for lz in (-13.0, -7.8, -2.6, 2.6, 7.8, 13.0):
        r.box((0.0, 3.26, lz), (1.35, 0.05, 0.32), "cedbe8", finish="glow")

    # Wall clock frame on West wall (z = 0.0)
    r.cyl((-2.64, 2.38, 0.0), 0.24, 0.06, "2d3138", finish="metal", sides=18, rot_z=math.pi * 0.5)
    r.clock((-2.59, 2.38, 0.0), height_m=0.10, color="ff5544", rot_y=math.pi * 0.5)

    # North & South end plaques
    r.label("第三教学楼 · 23:47 东廊", (0.0, 2.52, -16.92), height_m=0.19, color="e6ecf0", rot_y=0.0)
    r.label("廊道守则：无异常向前走，有异常立刻回头", (0.0, 2.18, -16.92), height_m=0.14, color="ffcf73", rot_y=0.0)
    r.box((0.0, 2.86, -16.90), (1.1, 0.26, 0.06), "c83030", finish="glow")

    r.label("返回校园出口", (0.0, 2.48, 16.92), height_m=0.17, color="f2f4f6", rot_y=math.pi)
    r.box((0.0, 2.82, 16.90), (1.1, 0.24, 0.06), "3aa878", finish="glow")
    return r


def build_lab_b1() -> RoomBuilder:
    """唐敖庆地下旧仪器室 (11m x 14m x 3.3m)."""
    r = RoomBuilder(fov=58.0)
    r.room_shell(
        width=11.0,
        depth=14.0,
        height=3.3,
        floor_color="30363b",
        wall_color="494e52",
        ceiling_color="2b3035",
        floor_finish="tile",
        wall_finish="paint",
    )
    r.set_door((0.0, 0.0, 6.45))
    r.add_view((0.0, 1.62, 5.95), (0.0, 1.32, -5.0))
    r.add_view((-3.8, 1.62, 4.5), (1.0, 1.25, -3.0))
    r.add_view((3.8, 1.62, 4.5), (-1.0, 1.25, -3.0))

    # Dark green lower wainscot along all walls
    for sx in (-5.47, 5.47):
        r.box((sx, 0.62, 0.0), (0.05, 1.24, 13.8), "2d403b", finish="paint")
    r.box((0.0, 0.62, -6.97), (10.9, 1.24, 0.05), "2d403b", finish="paint")

    # Twin long lab instrument benches (x = -2.85 and +2.85) with oscilloscopes & specimen jars
    for side in (-1.0, 1.0):
        bx = side * 2.85
        r.box((bx, 0.82, 0.4), (1.35, 0.08, 5.6), "2a2e32", finish="metal", collide=True)
        r.box((bx, 0.40, 0.4), (1.18, 0.78, 5.3), "3a4648", finish="metal")
        # CRT oscilloscopes on each bench
        for oz in (-1.3, 1.5):
            r.box((bx, 1.08, oz), (0.48, 0.36, 0.44), "444c52", finish="metal")
            r.box((bx + (-side * 0.25), 1.11, oz), (0.02, 0.20, 0.24), "48f59a", finish="glow")
        # Glass specimen jars
        for jz in (0.0, 0.48, 2.4):
            r.cyl((bx, 1.06, jz), 0.11, 0.38, "9cd6d0", finish="glass", alpha=0.38, sides=14)
            r.cyl((bx, 1.27, jz), 0.09, 0.05, "2f3338", finish="metal", sides=14)
        # Outer wall reagent cabinet
        cx = side * 5.05
        r.box((cx, 1.15, 0.2), (0.76, 2.30, 6.2), "3b4448", finish="metal", collide=True)
        r.box((cx + (-side * 0.39), 1.45, 0.2), (0.03, 1.15, 5.8), "a2c8d4", finish="glass", alpha=0.25)

    # Central cylindrical acoustic resonator pedestal (z = -4.2, compact height so chalkboard stays legible)
    r.cyl((0.0, 0.44, -4.2), 0.78, 0.88, "3a4048", finish="metal", sides=20, collide=True)
    r.cyl((0.0, 1.18, -4.2), 0.34, 0.62, "c99b4a", finish="metal", sides=20)
    r.cyl((0.0, 1.56, -4.2), 0.42, 0.14, "56f0d8", finish="glow", sides=18)

    # North oak-framed chalkboard facing +Z (raised slightly above resonator silhouette)
    r.box((0.0, 2.15, -6.88), (5.8, 1.75, 0.08), "5b412e", finish="wood")
    r.box((0.0, 2.15, -6.82), (5.5, 1.52, 0.04), "233630", finish="paint")
    r.label("清湖声学共振实验 · 1998", (0.0, 2.60, -6.78), height_m=0.19, color="e6efe8", rot_y=0.0)
    r.label("f = 94.7 MHz · Δt = 23:47", (0.0, 2.18, -6.78), height_m=0.18, color="7ef5c8", rot_y=0.0)
    r.label("警告：共振启动时请关闭辅助灯源", (0.0, 1.74, -6.78), height_m=0.13, color="ff9b70", rot_y=0.0)

    # Overhead red emergency beacon housing + ducts
    r.cyl((0.0, 3.12, -4.2), 0.18, 0.24, "e03434", finish="glow", sides=14)
    for dx in (-2.85, 2.85):
        r.box((dx, 3.10, 0.0), (0.62, 0.32, 13.4), "555d64", finish="metal")
        r.box((dx, 3.26, 0.2), (0.28, 0.05, 3.2), "b2d0d8", finish="glow")

    # South exit sign
    r.box((0.0, 2.42, 6.92), (1.15, 0.26, 0.06), "c83232", finish="glow")
    r.label("安全出口", (0.0, 2.42, 6.87), height_m=0.14, color="fff2eb", rot_y=math.pi)
    return r


def main() -> int:
    rooms = (
        ("radio_studio.jlu", build_radio_studio()),
        ("archive_b1.jlu", build_archive_b1()),
        ("loop_hall.jlu", build_loop_hall()),
        ("lab_b1.jlu", build_lab_b1()),
    )
    for filename, builder in rooms:
        out_path = INTERIORS_DIR / filename
        builder.write(out_path)
        info = validate_jir3_file(out_path)
        print(
            f"[OK] {filename}: {info['bytes']} B, {info['views']} views, "
            f"{info['blocks']} blocks, {info['labels']} labels, "
            f"{info['groups']} groups ({info['instances']} inst)"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
