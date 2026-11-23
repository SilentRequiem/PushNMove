"""
Run by Blender, not system Python:

  blender --background --python tools/export_quaternius_blender.py -- \
      /path/to/Casual2_Male.gltf /path/to/PushNMove/PushNMove

Exports each selected animated character clip as its own USDZ. Blender's
USD exporter currently emits one animation sequence per USD file, so this
keeps the clips distinct. All generated assets are CC0 by Quaternius.
"""
import bpy
import math
import re
import sys
from pathlib import Path

CLIPS = ["Idle", "Walk", "Run", "Jump", "PickUp", "Shoot_OneHanded", "Walk_Carry", "Run_Carry", "StandUp", "Victory"]

if "--" not in sys.argv:
    raise SystemExit("Pass -- input.gltf output_directory")

source, dest = sys.argv[sys.argv.index("--") + 1:][:2]
source = Path(source).resolve()
dest = Path(dest).resolve()
dest.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))

armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
if not armatures:
    raise RuntimeError("No armature found in Quaternius glTF")
armature = armatures[0]

def normalized(value):
    return re.sub(r"[^a-z0-9]", "", value.lower())

def resolve(name):
    wanted = normalized(name)
    exact = [a for a in bpy.data.actions if normalized(a.name) == wanted]
    if exact:
        return exact[0]
    probable = [a for a in bpy.data.actions if normalized(a.name).endswith(wanted)]
    if probable:
        return probable[0]
    return None

print("Available actions:", [a.name for a in bpy.data.actions])
for name in CLIPS:
    action = resolve(name)
    if action is None:
        print("WARNING: Animation not found:", name)
        continue

    # Imported glTF animation may contain several NLA tracks.
    # Keep only the selected action active during each USDZ export.
    for obj in bpy.data.objects:
        if obj.animation_data is None:
            continue
        for track in obj.animation_data.nla_tracks:
            track.mute = True
        obj.animation_data.action = None

    data = armature.animation_data_create()
    data.action = action

    start = max(0, math.floor(action.frame_range[0]))
    end = max(start + 1, math.ceil(action.frame_range[1]))
    bpy.context.scene.frame_start = start
    bpy.context.scene.frame_end = end
    bpy.context.scene.frame_set(start)

    filename = f"QuaterniusHero_{name}.usdz"
    output = dest / filename
    print(f"Exporting {action.name} ({start}-{end}) -> {output}")
    bpy.ops.wm.usd_export(
        filepath=str(output),
        export_animation=True,
        export_armatures=True,
        export_materials=True,
        export_mesh_colors=True,
        selected_objects_only=False,
    )
    if not output.is_file() or output.stat().st_size == 0:
        raise RuntimeError(f"USDZ export did not produce: {output}")

print("Finished: verify the imported animation in Xcode / Reality Composer Pro")
