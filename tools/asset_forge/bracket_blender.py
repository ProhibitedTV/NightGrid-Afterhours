"""Offline Blender entry point for the service-line wall bracket proof."""
from math import cos, pi, sin
from pathlib import Path
import json
import sys

import bpy


def build(recipe, output):
    # Model in Blender X/Z with the bore normal to the X/Z plane. The GLB
    # exporter converts +Z up to +Y up and the front (-Y) to +Z.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    width, height, depth = recipe["dimensions_m"]
    bore = recipe["bore_m"] * .5
    lip = recipe["lip_m"]
    rings = [
        (width/2-lip, height/2-lip, 0),
        (width/2, height/2, lip),
        (width/2, height/2, depth*.46),
        (width/2-lip, height/2-lip, depth*.52),
        (bore+4*lip, bore+4*lip, depth*.52),
        (bore+3*lip, bore+3*lip, depth*.60),
        (bore+3*lip, bore+3*lip, depth-lip),
        (bore+2*lip, bore+2*lip, depth),
        (bore+lip, bore+lip, depth),
        (bore, bore, depth-lip),
        (bore, bore, lip),
        (bore+lip, bore+lip, 0),
    ]
    n = recipe["segments"]
    vertices, faces = [], []
    for k, (rx, rz, d) in enumerate(rings):
        for j in range(n):
            t = j*2*pi/n
            vertices.append((rx*cos(t), -d, rz*sin(t)))
            a, b = k*n, ((k+1) % len(rings))*n
            next_j = (j+1) % n
            faces.append((a+j, a+next_j, b+next_j, b+j))
    mesh = bpy.data.meshes.new("FlangedBore")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    if mesh.validate():
        raise ValueError("Invalid bracket topology")
    obj = bpy.data.objects.new("ServiceBracket", mesh)
    bpy.context.collection.objects.link(obj)
    uv = mesh.uv_layers.new(name="UV0")
    for face in mesh.polygons:
        k, j = divmod(face.index, n)
        # Each turned band owns a strip, including the closing seam.
        for loop, (du, dv) in zip(face.loop_indices, ((0,0),(1,0),(1,1),(0,1))):
            uv.data[loop].uv = ((j+du)/n, (k+dv)/len(rings))
        face.use_smooth = False
    mat = bpy.data.materials.new("Brushed alloy")
    mat.diffuse_color = (0.22, 0.25, 0.28, 1)
    mat.roughness = .38 + (recipe["seed"] % 9) * .01
    mat.metallic = .84
    if not mat.use_nodes:
        mat.use_nodes = True
    shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = mat.roughness
    shader.inputs["Metallic"].default_value = mat.metallic
    mesh.materials.append(mat)
    for name, y in (("SocketWall", 0), ("SocketPipe", -depth)):
        socket = bpy.data.objects.new(name, None)
        socket.parent = obj
        socket.location.y = y
        bpy.context.collection.objects.link(socket)
    result = bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
        export_yup=True, export_texcoords=True, export_normals=True,
        export_tangents=True, export_animations=False, export_cameras=False,
        export_lights=False, export_extras=False, export_materials="EXPORT")
    if result != {"FINISHED"}:
        raise RuntimeError("GLB export failed")


if __name__ == "__main__":
    recipe_path, output = sys.argv[sys.argv.index("--")+1:]
    recipe = json.loads(Path(recipe_path).read_text(encoding="utf-8"))
    if tuple(map(int, recipe["blender"].split("."))) != bpy.app.version:
        raise ValueError("Blender version does not match the recipe")
    if Path(output).exists():
        raise FileExistsError(output)
    build(recipe, Path(output))
