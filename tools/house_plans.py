#!/usr/bin/env python3
"""Denah rumah-rumah desa, diturunkan dari aturan desain arsitektur.

Aturan-aturan ini diadaptasi dari skill agen terbuka
`architectural-concept-design` (Mhrnqaruni, MIT,
https://github.com/Mhrnqaruni/ai-agent-skill-architectural-concept-design):
denah digambar sebagai data dulu (ruangan, dinding, bukaan, jendela,
tangga, perabot), lalu DIPERIKSA sebelum dibangun - setiap ruangan harus
bisa dicapai dari pintu masuk lewat sirkulasi, jendela ruangan huni
minimal 1/8 luas lantainya, tangga mengikuti 2 x rise + going =
0,60-0,65 m, dan perabot tidak boleh menembus dinding atau jalur pintu.

Satu-satunya sumber denah ada di sini. `replan_island.py` memanggil
`house_plan()` untuk menulis `plan` ke island.json, KitBuilding.gd
memakan `plan` yang sama apa adanya, dan `check_house_plans.py`
memeriksanya. Tidak ada aset rumah baru: builder hanya menyusun ulang
potongan kit yang sudah ada (dinding, lantai, tangga interior simple)
sesuai denah ini.

Koordinat lokal bangunan dalam meter, sama seperti KitBuilding.gd:
x ke timur, z ke selatan, titik nol di tengah tapak. Denah ditulis
untuk rumah berhadapan ke +z lalu dicerminkan bila pintu di -z.
"""

WALL_IN = 0.40          # muka dalam dinding luar dari garis denah tapak
PART = 0.12             # tebal dinding dalam
STAIR_W = 1.68          # lebar tangga interior kit (shop_stair_interior_simple)
STAIR_RUN = 4.62        # panjang jejak tangga kit yang sama, terukur dari GLB
RISERS = 18             # WALL_H 3,12 / 0,175 -> 18 risers (0,173 m)
RISE = round(3.12 / RISERS, 3)
GOING = round(STAIR_RUN / RISERS, 3)
HABITABLE = ("living", "bedroom", "kitchen", "study", "shop", "workshop")

KINDS = {
    "rumah": "house",
    "rumah-kecil": "house",
    "rumah-besar": "house",
    "rumah-tangga": "house",
    "menara": "tower",
    "pandai-besi": "workshop",
    "gudang": "warehouse",
    "kios": "kiosk",
}


def r2(v):
    return round(float(v) + 0.0, 2)


def rect(x0, z0, x1, z1):
    return [r2(x0), r2(z0), r2(x1), r2(z1)]


def slots(along):
    """Tengah tiap modul dinding 2 m, sama seperti _slot di KitBuilding.gd."""
    n = int(round(along / 2.0))
    return [r2(-along * 0.5 + 2.0 * (i + 0.5)) for i in range(n)]


def door_t(b):
    side = b.get("door", "+z")
    along = b["w"] if side in ("+z", "-z") else b["d"]
    centers = slots(along)
    n = len(centers)
    mid = n // 2 if n % 2 == 1 else n // 2 - 1
    return centers[mid]


def _room(name, use, rc, label, cutout=None):
    room = {"name": name, "use": use, "rect": rc, "label": [r2(label[0]), r2(label[1])]}
    if cutout:
        room["cutout"] = cutout
    return room


def _hwall(x0, x1, z):
    return rect(x0, z - PART / 2, x1, z + PART / 2)


def _vwall(x, z0, z1):
    return rect(x - PART / 2, z0, x + PART / 2, z1)


def _opening(wall, center, width, along_x):
    """Bukaan (celah dinding) sepanjang `width` berpusat di `center`."""
    if along_x:
        return rect(center - width / 2, wall[1] - 0.02, center + width / 2, wall[3] + 0.02)
    return rect(wall[0] - 0.02, center - width / 2, wall[2] + 0.02, center + width / 2)


def _overlap(a, b):
    x0, z0 = max(a[0], b[0]), max(a[1], b[1])
    x1, z1 = min(a[2], b[2]), min(a[3], b[3])
    if x1 <= x0 or z1 <= z0:
        return None
    return rect(x0, z0, x1, z1)


def _windows(b, rooms, level, front_inner, back_inner):
    """Jendela per ruangan: hanya di dinding luar, hanya di modul yang
    memang ada, minimal satu untuk tiap ruang huni (checker menagih
    rasio cahayanya). Kamar mandi/gudang dapat satu jendela tinggi di
    dinding belakang untuk ventilasi."""
    # Denah masih kanonik (+z = depan) di sini; pencerminan untuk rumah
    # berhadapan ke -z terjadi belakangan di _mirror().
    front = "+z"
    back = "-z"
    w, d = float(b["w"]), float(b["d"])
    ix = w / 2 - WALL_IN
    iz = d / 2 - WALL_IN
    dt = door_t(b)
    balcony = bool(b.get("balcony")) and level == 1
    out = []
    served_service = set()
    for side in ("+z", "-z", "+x", "-x"):
        along = w if side in ("+z", "-z") else d
        centers = slots(along)
        for idx, at in enumerate(centers):
            if idx == 0 or idx == len(centers) - 1:
                continue  # modul tepi tetap polos di bawah tiang sudut
            if side == front and abs(at - dt) < 0.01 and (level == 0 or balcony):
                continue  # slot pintu depan / pintu balkon
            def touches(room):
                rc = room["rect"]
                if side == "+z":
                    return rc[3] >= front_inner - 0.01 and rc[0] - 0.31 <= at <= rc[2] + 0.31
                if side == "-z":
                    return rc[1] <= back_inner + 0.01 and rc[0] - 0.31 <= at <= rc[2] + 0.31
                if side == "+x":
                    return rc[2] >= ix - 0.01 and rc[1] - 0.31 <= at <= rc[3] + 0.31
                return rc[0] <= -ix + 0.01 and rc[1] - 0.31 <= at <= rc[3] + 0.31
            hab = [room for room in rooms if room["use"] in HABITABLE and touches(room)]
            if hab:
                out.append({"side": side, "at": at, "service": False})
                continue
            if side == back:
                svc = [room for room in rooms if room["use"] in ("bath", "storage", "utility")
                       and touches(room) and room["name"] not in served_service]
                if svc:
                    served_service.add(svc[0]["name"])
                    out.append({"side": side, "at": at, "service": True})
    return out


def _stair(b, level, ix0, front_inner, back_inner):
    """Tangga lurus menempel dinding barat, naik dari arah pintu ke
    belakang. Kaki pertama diberi ruang napas dari dinding depan
    (1,4 m untuk tapak dalam, 0,55 m untuk tapak 6 m yang jejaknya
    4,62 m memang hampir sepanjang rumah)."""
    depth = front_inner - back_inner
    low_z = front_inner - (1.4 if depth >= 7.0 else 0.55)
    high_z = low_z - STAIR_RUN
    x0, x1 = ix0 + 0.05, ix0 + 0.05 + STAIR_W
    cx = (x0 + x1) / 2
    strip = high_z - back_inner
    if strip >= 0.8:
        arrive = [cx, high_z - 0.35]
    else:
        arrive = [x1 + 0.12, high_z + 0.25]
    return {
        "level": level,
        "rect": rect(x0, high_z, x1, low_z),
        "width": STAIR_W,
        "risers": RISERS,
        "rise": RISE,
        "going": GOING,
        "comfort": r2(2 * RISE + GOING),
        "origin": [r2(cx), r2(low_z)],
        "rot": 0,
        "foot": [r2(x1 + 0.45), r2(low_z - 0.4)],
        "arrive": [r2(arrive[0]), r2(arrive[1])],
    }


def _house_levels(b, kind):
    w, d = float(b["w"]), float(b["d"])
    storeys = int(b.get("storeys", 1))
    ix0, ix1 = -(w / 2 - WALL_IN), (w / 2 - WALL_IN)
    iz1 = d / 2 - WALL_IN           # muka dalam dinding depan (+z kanonik)
    iz0 = -iz1                     # dinding belakang
    dt = door_t(b)
    # 3,0 m untuk tapak 6 m: partisi longitudinal tidak jatuh tepat di
    # tengah slot jendela samping (z=0), yang akan membelah satu unit
    # jendela ke dua ruangan.
    front_depth = min(3.4, max(2.6, d * 0.45)) if kind == "house" else \
        (3.4 if kind == "workshop" else 3.0)
    long_z = iz1 - front_depth
    lat_x = 0.2 if w >= 8 else -0.6
    stair = _stair(b, 0, ix0, iz1, iz0) if storeys > 1 else None
    sx1 = stair["rect"][2] if stair else ix0
    levels = []

    # ---- lantai dasar -------------------------------------------------
    rooms, walls, openings = [], [], []
    if kind == "house":
        living = _room("Ruang keluarga + dapur", "living",
                       rect(sx1, long_z, ix1, iz1),
                       (sx1 + 0.9, (long_z + iz1) / 2))
        bath_cut = _overlap(rect(ix0, iz0, lat_x, long_z), stair["rect"]) if stair else None
        bath = _room("Kamar mandi + gudang kecil", "bath",
                     rect(ix0, iz0, lat_x, long_z),
                     ((max(ix0, sx1) + lat_x) / 2, (iz0 + long_z) / 2), bath_cut)
        bed = _room("Kamar tidur", "bedroom", rect(lat_x, iz0, ix1, long_z),
                    (ix1 - 0.7, (iz0 + long_z) / 2))
        rooms = [living, bath, bed]
        long_wall = _hwall(sx1, ix1, long_z)
        walls = [long_wall, _vwall(lat_x, iz0, long_z)]
        openings = [
            {"rect": _opening(long_wall, (sx1 + lat_x) / 2, 0.9, True), "width": 0.9},
            {"rect": _opening(long_wall, (lat_x + ix1) / 2, 0.9, True), "width": 0.9},
        ]
    elif kind == "workshop":
        hall = _room("Ruang tempa + pajangan", "workshop", rect(sx1, long_z, ix1, iz1),
                     (sx1 + 0.9, (long_z + iz1) / 2))
        store_cut = _overlap(rect(ix0, iz0, lat_x, long_z), stair["rect"]) if stair else None
        store = _room("Gudang", "storage", rect(ix0, iz0, lat_x, long_z),
                      ((max(ix0, sx1) + lat_x) / 2, (iz0 + long_z) / 2), store_cut)
        wash = _room("Ruang bilas", "utility", rect(lat_x, iz0, ix1, long_z),
                     (ix1 - 0.7, (iz0 + long_z) / 2))
        rooms = [hall, store, wash]
        long_wall = _hwall(sx1, ix1, long_z)
        walls = [long_wall, _vwall(lat_x, iz0, long_z)]
        openings = [
            {"rect": _opening(long_wall, (sx1 + lat_x) / 2, 1.2, True), "width": 1.2},
            {"rect": _opening(long_wall, (lat_x + ix1) / 2, 1.2, True), "width": 1.2},
        ]
    elif kind == "warehouse":
        loading = _room("Ruang bongkar muat", "workshop", rect(sx1, long_z, ix1, iz1),
                        (sx1 + 0.9, (long_z + iz1) / 2))
        storage = _room("Gudang", "storage", rect(sx1, iz0, ix1, long_z),
                        ((sx1 + ix1) / 2, (iz0 + long_z) / 2))
        rooms = [loading, storage]
        long_wall = _hwall(sx1, ix1, long_z)
        walls = [long_wall]
        openings = [{"rect": _opening(long_wall, (sx1 + ix1) / 2, 1.6, True), "width": 1.6}]
    elif kind == "kiosk":
        sales = _room("Ruang jualan", "shop", rect(ix0, long_z, ix1, iz1),
                      ((ix0 + ix1) / 2, (long_z + iz1) / 2))
        store = _room("Gudang", "storage", rect(ix0, iz0, ix1, long_z),
                      ((ix0 + ix1) / 2, (iz0 + long_z) / 2))
        rooms = [sales, store]
        long_wall = _hwall(ix0, ix1, long_z)
        walls = [long_wall]
        openings = [{"rect": _opening(long_wall, dt + 2.0, 1.6, True), "width": 1.6}]
    elif kind == "tower":
        entry = _room("Ruang masuk", "hall", rect(ix0, long_z, ix1, iz1),
                      ((ix0 + ix1) / 2, (long_z + iz1) / 2))
        store_cut = _overlap(rect(ix0, iz0, ix1, long_z), stair["rect"]) if stair else None
        store = _room("Gudang bawah", "storage", rect(ix0, iz0, ix1, long_z),
                      (ix1 - 1.4, (iz0 + long_z) / 2), store_cut)
        rooms = [entry, store]
        long_wall = _hwall(ix0, ix1, long_z)
        walls = [long_wall]
        openings = [{"rect": _opening(long_wall, dt + 0.2, 1.2, True), "width": 1.2}]
    levels.append({"rooms": rooms, "walls": walls, "openings": openings,
                   "windows": _windows(b, rooms, 0, iz1, iz0)})

    # ---- lantai atas ---------------------------------------------------
    for lv in range(1, storeys):
        rooms, walls, openings = [], [], []
        st = [s for s in [_stair(b, lv - 1, ix0, iz1, iz0)]][0] if storeys > 1 else None
        srect = st["rect"] if st else None
        if kind == "warehouse":
            land_cut = _overlap(rect(ix0, iz0, lat_x, long_z), srect) if srect else None
            land_lbl_x = (max(ix0, sx1) + lat_x) / 2
            landing = _room("Landing", "hall", rect(ix0, iz0, lat_x, long_z),
                            (land_lbl_x, (iz0 + long_z) / 2), land_cut)
            storage = _room("Gudang atas", "storage", rect(lat_x, iz0, ix1, iz1),
                            ((lat_x + ix1) / 2, (iz0 + iz1) / 2))
            rooms = [landing, storage]
            lat_wall = _vwall(lat_x, iz0, long_z)
            walls = [lat_wall]
            openings = [{"rect": _opening(lat_wall, (iz0 + long_z) / 2, 1.2, False), "width": 1.2}]
        elif kind == "tower":
            land_cut = _overlap(rect(ix0, iz0, lat_x, long_z), srect) if srect else None
            strip = srect[1] - iz0 if srect else 0.0
            if strip >= 0.8:
                land_label = ((srect[0] + srect[2]) / 2, (iz0 + srect[1]) / 2)
            else:
                land_label = ((sx1 + lat_x) / 2, (iz0 + long_z) / 2)
            landing = _room("Landing", "hall", rect(ix0, iz0, lat_x, long_z), land_label, land_cut)
            bed = _room("Kamar tidur", "bedroom", rect(lat_x, iz0, ix1, long_z),
                        (ix1 - 0.7, (iz0 + long_z) / 2))
            front_name = "Ruang duduk + balkon" if (lv == 1 and b.get("balcony")) else "Kamar atas"
            front_use = "living" if (lv == 1 and b.get("balcony")) else "bedroom"
            frontr = _room(front_name, front_use, rect(sx1, long_z, ix1, iz1),
                           (sx1 + 0.9, (long_z + iz1) / 2))
            rooms = [landing, bed, frontr]
            long_wall = _hwall(sx1, ix1, long_z)
            lat_wall = _vwall(lat_x, iz0, long_z)
            walls = [long_wall, lat_wall]
            openings = [
                {"rect": _opening(long_wall, (sx1 + lat_x) / 2, 0.9, True), "width": 0.9},
                {"rect": _opening(lat_wall, (iz0 + long_z) / 2, 0.9, False), "width": 0.9},
            ]
        else:  # house / workshop upstairs
            land_cut = _overlap(rect(ix0, iz0, lat_x, long_z), srect) if srect else None
            strip = srect[1] - iz0 if srect else 0.0
            if strip >= 0.8:
                land_label = ((srect[0] + srect[2]) / 2, (iz0 + srect[1]) / 2)
            else:
                land_label = ((sx1 + lat_x) / 2, (iz0 + long_z) / 2)
            landing = _room("Landing + tangga", "hall", rect(ix0, iz0, lat_x, long_z),
                            land_label, land_cut)
            bed = _room("Kamar tidur", "bedroom", rect(lat_x, iz0, ix1, long_z),
                        (ix1 - 0.7, (iz0 + long_z) / 2))
            front_name = "Ruang belajar + balkon" if b.get("balcony") else "Ruang belajar"
            front_use = "study" if b.get("balcony") else "study"
            frontr = _room(front_name, front_use, rect(sx1, long_z, ix1, iz1),
                           (sx1 + 0.9, (long_z + iz1) / 2))
            rooms = [landing, bed, frontr]
            long_wall = _hwall(sx1, ix1, long_z)
            lat_wall = _vwall(lat_x, iz0, long_z)
            walls = [long_wall, lat_wall]
            openings = [
                {"rect": _opening(long_wall, (sx1 + lat_x) / 2, 0.9, True), "width": 0.9},
                {"rect": _opening(lat_wall, (iz0 + long_z) / 2, 0.9, False), "width": 0.9},
            ]
        levels.append({"rooms": rooms, "walls": walls, "openings": openings,
                       "windows": _windows(b, rooms, lv, iz1, iz0)})
    stairs = [_stair(b, lv, ix0, iz1, iz0) for lv in range(storeys - 1)] if storeys > 1 else []
    return {"levels": levels, "stairs": stairs}


# Perabot rumah Zhao (HouseInterior.gd): persegi lantainya, supaya checker
# bisa menagih tabrakan dan jalur pintu dari data yang sama dengan builder.
RUMAH_FURNITURE = [
    {"name": "bed", "rect": [0.83, -3.48, 2.27, -1.22]},
    {"name": "nightstand", "rect": [2.30, -3.46, 2.94, -2.84]},
    {"name": "bench", "rect": [0.38, -0.56, 1.42, -0.14]},
    {"name": "table", "rect": [0.44, 1.19, 1.36, 2.61]},
    {"name": "stool", "rect": [-0.13, 1.67, 0.33, 2.13]},
    {"name": "kitchen_counter", "rect": [3.00, 0.95, 3.60, 2.85]},
    {"name": "fridge", "rect": [2.93, 2.93, 3.57, 3.57]},
]


def _mirror(plan):
    """Cerminkan denah kanonik (+z) untuk rumah berhadapan ke -z."""
    def rz(v):
        return r2(-v)
    def rrect(rc):
        return [rc[0], rz(rc[3]), rc[2], rz(rc[1])]
    def rpt(p):
        return [p[0], rz(p[1])]
    for lv in plan["levels"]:
        for room in lv["rooms"]:
            room["rect"] = rrect(room["rect"])
            room["label"] = rpt(room["label"])
            if "cutout" in room:
                room["cutout"] = rrect(room["cutout"])
        lv["walls"] = [rrect(w) for w in lv["walls"]]
        for op in lv["openings"]:
            op["rect"] = rrect(op["rect"])
        for win in lv["windows"]:
            if win["side"] in ("+x", "-x"):
                win["at"] = rz(win["at"])
            elif win["side"] == "+z":
                win["side"] = "-z"
            else:
                win["side"] = "+z"
    for st in plan["stairs"]:
        st["rect"] = rrect(st["rect"])
        st["origin"] = rpt(st["origin"])
        st["foot"] = rpt(st["foot"])
        st["arrive"] = rpt(st["arrive"])
        st["rot"] = 180
    return plan


def house_plan(b):
    """Denah lengkap satu bangunan (bukan kafe ShopHouse)."""
    kind = KINDS.get(b["name"])
    if kind is None:
        return None
    plan = _house_levels(b, kind)
    if b["name"] == "rumah":
        plan["levels"][0]["furniture"] = [dict(f) for f in RUMAH_FURNITURE]
        plan["levels"][0]["points"] = {"bed_stand": [2.85, -1.8]}
        plan["front_hinge"] = [r2(door_t(b) - 0.58), r2(float(b["d"]) / 2 - WALL_IN)]
    if b.get("door", "+z") == "-z":
        plan = _mirror(plan)
        if b["name"] == "rumah":
            plan["front_hinge"] = rpt(plan["front_hinge"])
    plan["kind"] = kind
    return plan


if __name__ == "__main__":
    import sys
    import json
    plan_path = sys.argv[1] if len(sys.argv) > 1 else "game/game/world/island.json"
    with open(plan_path) as fh:
        island = json.load(fh)
    for b in island["buildings"]:
        if not b.get("shop"):
            print(b["name"], json.dumps(house_plan(b))[:120], "...")
