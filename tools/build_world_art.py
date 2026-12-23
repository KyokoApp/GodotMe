"""Light world models for phones, from Quaternius' CC0 MegaKits.

    python tools/build_world_art.py NATURE_GLTF_DIR VILLAGE_GLTF_DIR OUT_DIR [PREVIEW_DIR]

Needs the bpy module and Pillow. nature.glb holds the plants and rocks with thinner
trunks and small textures; house.glb is one cottage put together from wall,
window, door and roof pieces, merged into a mesh with one surface per material.
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector
from PIL import Image

NATURE, VILLAGE, OUT = sys.argv[1:4]
PREVIEW = sys.argv[4] if len(sys.argv) > 4 else ""
TMP = "/tmp/world_art_textures"
os.makedirs(TMP, exist_ok=True)

# name -> triangles kept in its woody or stony part (None: as authored)
PLANTS = {
    "CommonTree_1": 900, "CommonTree_2": 900, "CommonTree_5": 700,
    "Bush_Common": None, "Grass_Common_Short": 60, "Flower_3_Group": 260, "Flower_4_Single": 260,
    "Rock_Medium_1": None, "Rock_Medium_2": None, "Rock_Medium_3": 300, "Pebble_Round_1": 60,
}


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load(folder, name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, name + ".gltf"))
    fresh = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in fresh if o.type == "MESH"]
    for o in meshes:
        world = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = world
    for o in fresh:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    return meshes


def activate(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def join(objects, name):
    activate(objects)
    if len(objects) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = o.data.name = name
    return o


def thin(o, count):
    """Collapses edges until `count` triangles are left."""
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if count is None or tris <= count:
        return
    activate([o])
    # The glTF splits vertices along texture seams; the trunk tears open unless
    # they are welded first.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.mesh.remove_doubles(threshold=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")
    m = o.modifiers.new("thin", "DECIMATE")
    m.ratio = count / tris
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.shade_smooth()


def small_material(name, texture, folder, size, alpha):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    shader = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = 1.0
    shader.inputs["Metallic"].default_value = 0.0
    image = Image.open(os.path.join(folder, texture)).convert("RGBA" if alpha else "RGB")
    image.thumbnail((size, size))
    path = os.path.join(TMP, name + (".png" if alpha else ".jpg"))
    image.save(path, quality=86, optimize=True)
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(path)
    m.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    if alpha:
        m.node_tree.links.new(node.outputs["Alpha"], shader.inputs["Alpha"])
    return m


def strip(o):
    for layer in list(o.data.color_attributes):
        o.data.color_attributes.remove(layer)
    while len(o.data.uv_layers) > 1:
        o.data.uv_layers.remove(o.data.uv_layers[-1])


def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=False, export_tangents=False, export_vertex_color="NONE", export_image_format="AUTO", export_yup=True)
    print(path, os.path.getsize(path))


def nature():
    clear()
    made = {
        "Bark_NormalTree": small_material("Bark", "Bark_NormalTree.png", NATURE, 256, False),
        "Leaves_NormalTree": small_material("TreeLeaves", "Leaves_NormalTree_C.png", NATURE, 256, True),
        "Leaves_TwistedTree": small_material("BushLeaves", "Leaves_TwistedTree_C.png", NATURE, 256, True),
        "Leaves": small_material("PlantLeaves", "Leaves.png", NATURE, 256, True),
        "Flowers": small_material("Flowers", "Flowers.png", NATURE, 128, True),
        "Grass": small_material("Grass", "Grass.png", NATURE, 64, False),
        "Rocks": small_material("Rocks", "Rocks_Diffuse.png", NATURE, 256, False),
        "PathRocks": small_material("Pebbles", "PathRocks_Diffuse.png", NATURE, 128, False),
    }
    for index, (name, count) in enumerate(PLANTS.items()):
        parts = load(NATURE, name)
        whole = join(parts, name)
        activate([whole])
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="MATERIAL")
        bpy.ops.object.mode_set(mode="OBJECT")
        parts = list(bpy.context.selected_objects)
        for part in parts:
            source = part.data.materials[part.data.polygons[0].material_index].name.split(".")[0]
            part.data.materials.clear()
            part.data.materials.append(made[source])
            strip(part)
            leafy = source.startswith("Leaves_") or source == "Flowers"
            if not leafy:
                thin(part, count)
            print("  %s %s %d tris" % (name, source, sum(len(p.vertices) - 2 for p in part.data.polygons)))
        whole = join(parts, name)
        whole["order"] = index
    export(os.path.join(OUT, "nature.glb"))
    if PREVIEW:
        for index, o in enumerate(o for o in bpy.data.objects if o.type == "MESH"):
            o.location = ((index % 7) * 4.5 - 13, -(index // 7) * 7, 0)
        render("nature.png", Vector((0, -26, 11)), Vector((0, -3, 2)))


def house():
    clear()
    made = {}
    for name, texture in {"WoodTrim": "T_WoodTrim_BaseColor", "Plaster": "T_Plaster_BaseColor", "RoundTiles": "T_RoundTiles_BaseColor", "RockTrim": "T_RockTrim_BaseColor", "Brick": "T_Brick_BaseColor", "UnevenBrick": "T_UnevenBrick_BaseColor"}.items():
        made[name] = small_material(name, texture + ".png", VILLAGE, 512 if name in ("WoodTrim", "RoundTiles") else 256, False)
    glass = bpy.data.materials.new("Glass")
    glass.use_nodes = True
    next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.95, 0.62, 0.22, 1.0)
    made["WindowGlass"] = glass
    pieces = []

    def put(name, x, y, z, turn=0.0, scale=1.0):
        """Kit coordinates: y up, +z is the outside of a wall."""
        place = Matrix.Translation((x, -z, y)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)
        for o in load(VILLAGE, name):
            o.matrix_world = place @ o.matrix_world
            pieces.append(o)

    def side(x, z, turn, wall, window=True):
        put(wall, x, 0, z, turn)
        if window:
            put("Window_Wide_Round1", x, 0, z, turn)
            put("WindowShutters_Wide_Round_Open", x, 0, z, turn)

    glazed = "Wall_Plaster_Window_Wide_Round"
    for x in (-2, 2):
        side(x, 3, 0, glazed)
        side(x, -3, 180, "Wall_Plaster_Straight", False)
    side(0, -3, 180, glazed)
    put("Wall_Plaster_Door_Round", 0, 0, 3)
    put("DoorFrame_Round_WoodDark", 0, 0, 3)
    put("Door_1_Round", -0.53, 0, 3)
    for turn, x in ((90, 3), (-90, -3)):
        side(x, 0, turn, glazed)
        for z in (-2, 2):
            side(x, z, turn, "Wall_Plaster_Straight", False)
    for x in (-3, 3):
        for z in (-3, 3):
            put("Corner_Exterior_Wood", x, 0, z)
    put("Roof_RoundTiles_6x6", 0, 3, 0)
    put("Roof_Front_Brick6", 0, 3, 3)
    put("Roof_Front_Brick6", 0, 3, -3, 180)
    put("Prop_Chimney", 1.9, 3.4, -1.2)
    put("Prop_Crate", -3.9, 0, 1.6, 15)
    put("Prop_Crate", -3.8, 0, 0.3, 40, 0.8)
    for part in pieces:
        for slot in part.material_slots:
            source = slot.material.name.split(".")[0].replace("MI_", "").replace("_Wear", "")
            slot.material = made[source]
        strip(part)
    whole = join(pieces, "House")
    bpy.ops.object.material_slot_remove_unused()
    # One slot per material keeps it at one draw call each.
    first = {}
    slots = [s.material.name for s in whole.material_slots]
    for p in whole.data.polygons:
        p.material_index = first.setdefault(slots[p.material_index], p.material_index)
    bpy.ops.object.material_slot_remove_unused()
    print("  house %d tris, %s" % (sum(len(p.vertices) - 2 for p in whole.data.polygons), [s.material.name for s in whole.material_slots]))
    export(os.path.join(OUT, "house.glb"))
    if PREVIEW:
        render("house.png", Vector((10, -14, 7)), Vector((0, 0, 3)))
        render("house_back.png", Vector((-11, 12, 7)), Vector((0, 0, 3)))


def render(name, eye, target):
    scene = bpy.context.scene
    camera = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    scene.collection.objects.link(camera)
    camera.location = eye
    camera.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    if "sun" not in bpy.data.objects:
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = 3
        sun.rotation_euler = (0.8, 0.2, 0.6)
        scene.collection.objects.link(sun)
        scene.world = bpy.data.worlds.new("w")
        scene.world.use_nodes = True
        scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.75, 1, 1)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1100, 700
    scene.render.filepath = os.path.join(PREVIEW, name)
    bpy.ops.render.render(write_still=True)


os.makedirs(OUT, exist_ok=True)
nature()
house()
