#!/usr/bin/env python3
"""Pemeriksa denah rumah, adaptasi dari aturan skill
`architectural-concept-design` (Mhrnqaruni, MIT) ke denah
`island.json` kita. Memeriksa, sebelum builder menyusun apa pun:

ERROR (denah ditolak):
  reach       setiap ruangan bisa dicapai dari pintu masuk (lantai
              dasar) atau tangga (lantai atas) lewat sirkulasi -
              flood-fill grid 0,1 m menembus dinding hanya lewat
              bukaan pintu, sama seperti mesin aslinya.
  clash       perabot rumah Zhao tidak menembus perabot lain,
              dinding dalam, atau jalur masuk ruangan (zona di depan
              bukaan pintu), dan ayunan pintu depan bersih.
  plan        tidak ada plan / tingkat tidak cocok dengan storeys /
              ruangan tumpang tindih / label di dalam dinding.
WARNING (ditinjau manusia, tidak menggagalkan):
  daylight    kaca ruangan huni di bawah 1/8 luas lantainya.
  bedroom     kamar tidur di bawah 7 m2.
  stair       rise/going/kenyamanan/lebar tangga di luar kebiasaan.

Jalankan:  python3 tools/check_house_plans.py [island.json]
Keluar 1 bila ada ERROR. Dipakai juga oleh tests/test_island_shore.py.
"""

import json
import math
import os
import sys
from collections import deque

STEP = 0.1
WALL_IN = 0.40
GLASS_AREA = 1.61      # kaca satu unit jendela kit (1,22 x 1,32 m)
DAYLIGHT = 0.125
MIN_BEDROOM = 7.0
HABITABLE = ("living", "bedroom", "kitchen", "study", "shop", "workshop")


def slots(along):
    n = int(round(along / 2.0))
    return [-along * 0.5 + 2.0 * (i + 0.5) for i in range(n)]


def door_t(b):
    side = b.get("door", "+z")
    along = b["w"] if side in ("+z", "-z") else b["d"]
    centers = slots(along)
    n = len(centers)
    mid = n // 2 if n % 2 == 1 else n // 2 - 1
    return centers[mid]


def area(rc):
    return max(0.0, rc[2] - rc[0]) * max(0.0, rc[3] - rc[1])


def overlap(a, b):
    x0, z0 = max(a[0], b[0]), max(a[1], b[1])
    x1, z1 = min(a[2], b[2]), min(a[3], b[3])
    if x1 <= x0 or z1 <= z0:
        return 0.0
    return (x1 - x0) * (z1 - z0)


def inside(pt, rc, m=0.0):
    return rc[0] + m < pt[0] < rc[2] - m and rc[1] + m < pt[1] < rc[3] - m


def expand(rc, d):
    return [rc[0] - d, rc[1] - d, rc[2] + d, rc[3] + d]


class Findings:
    def __init__(self):
        self.items = []

    def error(self, rule, where, msg):
        self.items.append({"severity": "error", "rule": rule, "where": where, "message": msg})

    def warn(self, rule, where, msg):
        self.items.append({"severity": "warning", "rule": rule, "where": where, "message": msg})

    def errors(self):
        return [f for f in self.items if f["severity"] == "error"]


def _grid(inner):
    nx = max(1, int(math.ceil((inner[2] - inner[0]) / STEP)))
    nz = max(1, int(math.ceil((inner[3] - inner[1]) / STEP)))
    return nx, nz


def _cell(inner, nx, nz, pt):
    i = min(nx - 1, max(0, int((pt[0] - inner[0]) / STEP)))
    j = min(nz - 1, max(0, int((pt[1] - inner[1]) / STEP)))
    return i, j


def _center(inner, i, j):
    return (inner[0] + (i + 0.5) * STEP, inner[1] + (j + 0.5) * STEP)


def _reach(inner, blocked_rects, start, nx, nz):
    """Flood-fill; blocked_rects menutup sel yang pusatnya di dalamnya."""
    def blocked(i, j):
        p = _center(inner, i, j)
        return any(inside(p, rc, -0.001) for rc in blocked_rects)
    si, sj = _cell(inner, nx, nz, start)
    if blocked(si, sj):
        found = None
        for ring in range(1, 12):
            cand = [(si + di, sj + dj) for di in range(-ring, ring + 1) for dj in range(-ring, ring + 1)
                    if max(abs(di), abs(dj)) == ring and 0 <= si + di < nx and 0 <= sj + dj < nz]
            free = [c for c in cand if not blocked(*c)]
            if free:
                found = min(free, key=lambda c: (c[0] - si) ** 2 + (c[1] - sj) ** 2)
                break
        if found is None:
            return None, blocked
        si, sj = found
    seen = [[False] * nz for _ in range(nx)]
    seen[si][sj] = True
    q = deque([(si, sj)])
    while q:
        i, j = q.popleft()
        for a, bb in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if 0 <= a < nx and 0 <= bb < nz and not seen[a][bb] and not blocked(a, bb):
                seen[a][bb] = True
                q.append((a, bb))
    return seen, blocked


def _check_windows(b, plan, f):
    w, d = float(b["w"]), float(b["d"])
    ix = w / 2 - WALL_IN
    iz = d / 2 - WALL_IN
    front = b.get("door", "+z")
    dt = door_t(b)
    for lv, level in enumerate(plan["levels"]):
        rooms = level["rooms"]
        assigned = {id(r): 0 for r in rooms}
        for win in level.get("windows", []):
            side, at = win["side"], float(win["at"])
            along = w if side in ("+z", "-z") else d
            centers = slots(along)
            if not any(abs(at - c) < 0.01 for c in centers):
                f.error("plan", b["name"], "L%d window at %.2f on %s is not a kit module centre" % (lv, at, side))
                continue
            idx = min(range(len(centers)), key=lambda i: abs(centers[i] - at))
            if idx == 0 or idx == len(centers) - 1:
                f.error("plan", b["name"], "L%d window at %.2f on %s sits on a corner-post module" % (lv, at, side))
            if side == front and abs(at - dt) < 0.01 and (lv == 0 or (lv == 1 and b.get("balcony"))):
                f.error("plan", b["name"], "L%d window at %.2f on %s is in the doorway slot" % (lv, at, side))
            # ruangan penerima: sisi luar yang ditempel ruangan itu, dengan
            # tumpang-tindih bentang jendela (1,48 m) terbesar
            best, best_ov = None, 0.2
            for room in rooms:
                rc = room["rect"]
                if side == "+z" and rc[3] < iz - 0.01:
                    continue
                if side == "-z" and rc[1] > -iz + 0.01:
                    continue
                if side == "+x" and rc[2] < ix - 0.01:
                    continue
                if side == "-x" and rc[0] > -ix + 0.01:
                    continue
                lo, hi = (rc[0], rc[2]) if side in ("+z", "-z") else (rc[1], rc[3])
                ov = min(hi, at + 0.74) - max(lo, at - 0.74)
                if ov > best_ov:
                    best, best_ov = room, ov
            if best is not None:
                assigned[id(best)] += 1
        for room in rooms:
            if room["use"] not in HABITABLE:
                continue
            a = area(room["rect"]) - (overlap(room["rect"], room["cutout"]) if room.get("cutout") else 0.0)
            n = assigned[id(room)]
            if n == 0:
                f.warn("daylight", b["name"], "L%d %r has no window" % (lv, room["name"]))
            elif a > 0 and n * GLASS_AREA / a < DAYLIGHT:
                f.warn("daylight", b["name"],
                       "L%d %r glazing %.0f%% of %.1f m2 (target %.0f%%)" % (lv, room["name"], 100 * n * GLASS_AREA / a, a, 100 * DAYLIGHT))


def _check_level_reach(b, plan, lv, level, inner, f):
    nx, nz = _grid(inner)
    walls = level.get("walls", [])
    openings = [op["rect"] for op in level.get("openings", [])]
    # dinding yang sudah dipotong bukaannya: sel di dalam bukaan bebas
    wall_rects = []
    for wall in walls:
        # potong manual per sumbu: keeping rects as-is and letting openings
        # punch through in the blocked test below is equivalent on a grid
        wall_rects.append(wall)
    stair_rects = [s["rect"] for s in plan.get("stairs", []) if s["level"] in (lv, lv - 1)]

    def make_blocked(extra):
        rects = list(wall_rects) + list(stair_rects) + list(extra)
        def blocked(i, j):
            p = _center(inner, i, j)
            if any(inside(p, rc, -0.001) for rc in openings):
                return False
            return any(inside(p, rc, -0.001) for rc in rects)
        return blocked

    def bfs(start, extra):
        blocked = make_blocked(extra)
        si, sj = _cell(inner, nx, nz, start)
        if blocked(si, sj):
            found = None
            for ring in range(1, 12):
                cand = [(si + di, sj + dj) for di in range(-ring, ring + 1) for dj in range(-ring, ring + 1)
                        if max(abs(di), abs(dj)) == ring and 0 <= si + di < nx and 0 <= sj + dj < nz]
                free = [c for c in cand if not blocked(*c)]
                if free:
                    found = min(free, key=lambda c: (c[0] - si) ** 2 + (c[1] - sj) ** 2)
                    break
            if found is None:
                return None, blocked
            si, sj = found
        seen = [[False] * nz for _ in range(nx)]
        seen[si][sj] = True
        q = deque([(si, sj)])
        while q:
            i, j = q.popleft()
            for a, bb in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if 0 <= a < nx and 0 <= bb < nz and not seen[a][bb] and not blocked(a, bb):
                    seen[a][bb] = True
                    q.append((a, bb))
        return seen, blocked

    def reached(seen, blocked, pt):
        i, j = _cell(inner, nx, nz, pt)
        return seen is not None and seen[i][j] and not blocked(i, j)

    if lv == 0:
        side = b.get("door", "+z")
        dt = door_t(b)
        if side == "+z":
            start = [dt, inner[3] - 0.3]
        elif side == "-z":
            start = [dt, inner[1] + 0.3]
        elif side == "+x":
            start = [inner[2] - 0.3, dt]
        else:
            start = [inner[0] + 0.3, dt]
    else:
        up = [s for s in plan.get("stairs", []) if s["level"] == lv - 1]
        start = up[0]["arrive"] if up else level["rooms"][0]["label"]
    targets = [(r["name"], r["label"]) for r in level["rooms"]]
    targets += [("stair foot", s["foot"]) for s in plan.get("stairs", []) if s["level"] == lv]
    for pt_name, pt in (level.get("points") or {}).items():
        targets.append((pt_name, pt))
    seen, blocked = bfs(start, [])
    if seen is None:
        f.error("reach", b["name"], "L%d has no free cell to start from" % lv)
        return
    for name, pt in targets:
        if not reached(seen, blocked, pt):
            f.error("reach", b["name"], "L%d %s at %s cannot be reached from the entrance/stair" % (lv, name, pt))
    furniture = level.get("furniture")
    if furniture:
        extra = [expand(it["rect"], 0.15) for it in furniture]
        seen2, blocked2 = bfs(start, extra)
        if seen2 is None:
            f.error("reach", b["name"], "L%d route is furniture-blocked at the start" % lv)
            return
        for name, pt in targets:
            if not reached(seen2, blocked2, pt):
                f.error("reach", b["name"], "L%d %s cannot be reached past the furniture" % (lv, name))


def _check_furniture(b, plan, inner, f):
    for lv, level in enumerate(plan["levels"]):
        furniture = level.get("furniture") or []
        walls = level.get("walls", [])
        for it in furniture:
            rc = it["rect"]
            if rc[0] < inner[0] - 0.01 or rc[1] < inner[1] - 0.01 or rc[2] > inner[2] + 0.01 or rc[3] > inner[3] + 0.01:
                f.error("clash", b["name"], "L%d furniture %s leaves the room" % (lv, it["name"]))
            for wall in walls:
                if overlap(rc, wall) > 0.01:
                    f.error("clash", b["name"], "L%d furniture %s stands in a wall" % (lv, it["name"]))
                    break
        for i, a in enumerate(furniture):
            for other in furniture[i + 1:]:
                if overlap(a["rect"], other["rect"]) > 0.01:
                    f.error("clash", b["name"], "L%d furniture %s overlaps %s" % (lv, a["name"], other["name"]))
        # zona masuk di depan tiap bukaan pintu harus bersih (daun pintu
        # dalam kita memang tanpa daun, jadi yang ditagih adalah jalur
        # orangnya, 0,8 m di kedua sisi dinding)
        for op in level.get("openings", []):
            rc = op["rect"]
            # jalur masuk: lebar bukaan dipertahankan, diperpanjang 0,8 m
            # tegak lurus dinding ke kedua sisi
            if rc[2] - rc[0] >= rc[3] - rc[1]:
                zone = [rc[0], rc[1] - 0.8, rc[2], rc[3] + 0.8]
            else:
                zone = [rc[0] - 0.8, rc[1], rc[2] + 0.8, rc[3]]
            zone = [max(zone[0], inner[0]), max(zone[1], inner[1]), min(zone[2], inner[2]), min(zone[3], inner[3])]
            for it in furniture:
                if overlap(it["rect"], zone) > 0.01:
                    f.error("clash", b["name"], "L%d furniture %s blocks a doorway path" % (lv, it["name"]))
                    break
    hinge = plan.get("front_hinge")
    if hinge and plan["levels"]:
        furniture = plan["levels"][0].get("furniture") or []
        side = b.get("door", "+z")
        inside_sign = -1.0 if side == "+z" else 1.0
        r = 1.12
        struck = set()
        p = -r
        while p <= r:
            q = -r
            while q <= r:
                if p * p + q * q <= r * r and q * inside_sign >= 0:
                    pt = (hinge[0] + p, hinge[1] + q)
                    for it in furniture:
                        if inside(pt, it["rect"], -0.001):
                            struck.add(it["name"])
                q += 0.07
            p += 0.07
        for name in struck:
            f.error("clash", b["name"], "front door swings into %s" % name)


def check_building(b, f):
    name = b.get("name", "?")
    plan = b.get("plan")
    if not plan:
        f.error("plan", name, "no house plan in island.json")
        return
    w, d = float(b["w"]), float(b["d"])
    if abs(w / 2.0 - round(w / 2.0)) > 0.01 or abs(d / 2.0 - round(d / 2.0)) > 0.01:
        f.error("plan", name, "footprint is not whole 2 m kit modules")
    storeys = int(b.get("storeys", 1))
    levels = plan.get("levels", [])
    if len(levels) != storeys:
        f.error("plan", name, "plan has %d levels, building has %d storeys" % (len(levels), storeys))
        return
    inner = [-(w / 2 - WALL_IN), -(d / 2 - WALL_IN), (w / 2 - WALL_IN), (d / 2 - WALL_IN)]
    for lv, level in enumerate(levels):
        rooms = level["rooms"]
        for room in rooms:
            rc = room["rect"]
            if rc[0] < inner[0] - 0.01 or rc[1] < inner[1] - 0.01 or rc[2] > inner[2] + 0.01 or rc[3] > inner[3] + 0.01:
                f.error("plan", name, "L%d room %r leaves the inner walls" % (lv, room["name"]))
            if not inside(room["label"], rc, -0.3):
                f.error("plan", name, "L%d label of %r is outside its room" % (lv, room["name"]))
            if room.get("cutout") and inside(room["label"], room["cutout"], -0.001):
                f.error("plan", name, "L%d label of %r lies in its cutout" % (lv, room["name"]))
            if room["use"] == "bedroom":
                a = area(rc) - (overlap(rc, room["cutout"]) if room.get("cutout") else 0.0)
                if a < MIN_BEDROOM:
                    f.warn("bedroom", name, "L%d bedroom %r is %.1f m2 (minimum %.1f)" % (lv, room["name"], a, MIN_BEDROOM))
        for i, a in enumerate(rooms):
            for other in rooms[i + 1:]:
                if overlap(a["rect"], other["rect"]) > 0.01:
                    f.error("plan", name, "L%d rooms %r and %r overlap" % (lv, a["name"], other["name"]))
        for op in level.get("openings", []):
            if not any(overlap(op["rect"], wall) > 0.01 for wall in level.get("walls", [])):
                f.error("plan", name, "L%d opening %s is not in any wall" % (lv, op["rect"]))
            if op.get("width", 0) < 0.79:
                f.warn("plan", name, "L%d opening %.2f m is under the 0.8 m room-door minimum" % (lv, op.get("width", 0)))
    for st in plan.get("stairs", []):
        where = "%s stair L%d" % (name, st["level"])
        if st["width"] < 0.85:
            f.warn("stair", where, "flight is %.2f m wide (minimum 0.85)" % st["width"])
        if st["rise"] > 0.19:
            f.warn("stair", where, "rise %.3f m is too steep" % st["rise"])
        if st["going"] < 0.25:
            f.warn("stair", where, "going %.3f m is too short" % st["going"])
        if not (0.60 <= st["comfort"] <= 0.65):
            f.warn("stair", where, "2 x rise + going = %.3f m outside 0.60-0.65" % st["comfort"])
        depth = st["rect"][3] - st["rect"][1]
        width_used = st["rect"][2] - st["rect"][0]
        along, across = (depth, width_used) if depth >= width_used else (width_used, depth)
        if abs(along - st["risers"] * st["going"]) > 0.06:
            f.error("stair", where, "rectangle length %.2f m does not match %d risers x going" % (along, st["risers"]))
        if abs(across - st["width"]) > 0.06:
            f.error("stair", where, "rectangle width %.2f m does not match stair width %.2f" % (across, st["width"]))
    _check_windows(b, plan, f)
    _check_furniture(b, plan, inner, f)
    for lv, level in enumerate(levels):
        _check_level_reach(b, plan, lv, level, inner, f)


def check_island(plan):
    f = Findings()
    for b in plan.get("buildings", []):
        if b.get("shop") or b.get("stall") or b.get("garage"):
            continue
        check_building(b, f)
    return f


def main(argv):
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = argv[1] if len(argv) > 1 else os.path.join(root, "game", "game", "world", "island.json")
    with open(path) as fh:
        plan = json.load(fh)
    f = check_island(plan)
    for item in f.items:
        print("%s %-9s %-8s %s" % (item["severity"].upper(), item["rule"], item["where"], item["message"]))
    print("HOUSE_PLANS: %d error(s), %d warning(s)" % (len(f.errors()), len(f.items) - len(f.errors())))
    print("HOUSE_PLANS_OK" if not f.errors() else "HOUSE_PLANS_FAILED")
    return 1 if f.errors() else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
