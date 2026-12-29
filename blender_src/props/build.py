"""Baut alle Moebel und Gegenstaende als GLB nach game/models, dazu die Strukturtexturen.

    pip install bpy && python blender_src/props/build.py [name ...]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
from propkit import aquarium, aviary, birdroom, cat, dog, furniture, garden, guinea, hamster, items, kit, pony, structure, terrarium  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "game", "models")


def main():
    wanted = sys.argv[1:]
    if not wanted:
        structure.write(os.path.join(OUT, "structure"))
    if not wanted or "garden_scene" in wanted:
        garden.write_layout(os.path.join(os.path.dirname(OUT), "world", "garden_layout.gd"))
    for folder, makers in (("items", items.ITEMS + birdroom.SYMBOLS + garden.TOYS + garden.SYMBOLS + terrarium.SYMBOLS + dog.ITEMS + pony.ITEMS), ("furniture", furniture.FURNITURE + hamster.ROOM + guinea.ROOM + cat.ROOM + aquarium.ROOM + aviary.ROOM + birdroom.ROOM + terrarium.ROOM), ("hamster", hamster.CAGE), ("guinea", guinea.PEN), ("cat", cat.CORNER), ("aquarium", aquarium.INSIDE), ("aviary", aviary.INSIDE), ("terrarium", terrarium.INSIDES), ("garden", garden.GARDEN + dog.DOG + pony.PONY)):
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
        for make in makers:
            name = make.__name__
            if wanted and name not in wanted:
                continue
            bpy.ops.wm.read_factory_settings(use_empty=True)
            made = make()                                                # Liste von Teilen oder {Objektname: Teile}
            obs = [kit.join(n, parts) for n, parts in (made if isinstance(made, dict) else {name: made}).items()]
            ob = obs[0]
            bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, folder, name + ".glb"), export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
            tris = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)
            size = [round(v, 2) for v in ob.dimensions]
            print(f"[prop] {name}: {tris} Dreiecke, {size}, {len(ob.data.materials)} Materialien", flush=True)


main()
