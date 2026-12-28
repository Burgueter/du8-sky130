#!/usr/bin/env python3
"""
Convierte el layout ASIC SKY130A (du8_top.gds) a un modelo 3D glTF 2.0 binario
(.glb) usando las alturas físicas reales del stack sky130.lyd25 del PDK SKY130A.

Uso:
    nix develop github:efabless/openlane2 --command python3 \
        physical_design/gds/gds_to_3d.py \
        physical_design/gds/du8_top.gds \
        physical_design/gds/du8_top_3d.glb
"""

import array
import json
import struct
import sys
import klayout.db as pya

# Stack físico oficial SKY130A (sky130.lyd25) en micrómetros (um)
# (nombre, gds_layer, gds_datatype, z_start_um, height_um, [r,g,b,a], metallic, roughness)
SKY130_STACK = [
    ("nwell", 64, 20, -0.20, 0.20, [0.22, 0.42, 0.35, 1.0], 0.15, 0.70),
    ("diff",  65, 20, -0.10, 0.10, [0.18, 0.75, 0.38, 1.0], 0.25, 0.55),
    ("tap",   65, 44, -0.10, 0.10, [0.10, 0.55, 0.45, 1.0], 0.25, 0.55),
    ("poly",  66, 20,  0.00, 0.25, [0.92, 0.24, 0.24, 1.0], 0.35, 0.45),
    ("li1",   67, 20,  0.65, 0.20, [0.68, 0.42, 0.92, 1.0], 0.65, 0.35),
    ("met1",  68, 20,  1.20, 0.30, [0.22, 0.58, 0.98, 1.0], 0.80, 0.28),
    ("via1",  68, 44,  1.50, 0.35, [0.75, 0.88, 1.00, 1.0], 0.85, 0.25),
    ("met2",  69, 20,  1.85, 0.30, [0.95, 0.42, 0.68, 1.0], 0.82, 0.28),
    ("via2",  69, 44,  2.15, 0.35, [1.00, 0.80, 0.88, 1.0], 0.85, 0.25),
    ("met3",  70, 20,  2.50, 0.30, [0.18, 0.84, 0.82, 1.0], 0.85, 0.25),
    ("via3",  70, 44,  2.80, 0.35, [0.75, 0.98, 0.96, 1.0], 0.85, 0.25),
    ("met4",  71, 20,  3.15, 0.50, [0.98, 0.72, 0.18, 1.0], 0.88, 0.22),
    ("via4",  71, 44,  3.65, 0.40, [1.00, 0.92, 0.65, 1.0], 0.88, 0.22),
    ("met5",  72, 20,  4.05, 0.50, [0.95, 0.95, 0.98, 1.0], 0.92, 0.20),
]


def add_box(pos_arr, idx_arr, x0, y0, z0, x1, y1, z1, base_v):
    pos_arr.extend((
        x0, y0, z0,
        x1, y0, z0,
        x1, y0, z1,
        x0, y0, z1,
        x0, y1, z0,
        x1, y1, z0,
        x1, y1, z1,
        x0, y1, z1,
    ))
    b = base_v
    idx_arr.extend((
        b+4, b+7, b+6,  b+4, b+6, b+5,  # +Y (top)
        b+0, b+1, b+2,  b+0, b+2, b+3,  # -Y (bottom)
        b+3, b+2, b+6,  b+3, b+6, b+7,  # +Z (front)
        b+0, b+4, b+5,  b+0, b+5, b+1,  # -Z (back)
        b+1, b+5, b+6,  b+1, b+6, b+2,  # +X (right)
        b+0, b+3, b+7,  b+0, b+7, b+4,  # -X (left)
    ))


def build_glb(gds_path: str, glb_path: str):
    ly = pya.Layout()
    ly.read(gds_path)
    top = ly.top_cell()
    dbu = ly.dbu
    bbox = top.dbbox()

    cx = 0.5 * (bbox.left + bbox.right)
    cy = 0.5 * (bbox.bottom + bbox.top)

    bin_chunks = bytearray()
    buffer_views = []
    accessors = []
    materials = []
    meshes = []
    nodes = []

    def append_bin(raw_bytes: bytes) -> int:
        offset = len(bin_chunks)
        bin_chunks.extend(raw_bytes)
        pad = (4 - (len(bin_chunks) % 4)) % 4
        if pad:
            bin_chunks.extend(b"\x00" * pad)
        return offset

    def add_layer_mesh(name, boxes, z0, z1, color, metallic, roughness):
        if not boxes:
            return
        pos_arr = array.array("f")
        idx_arr = array.array("I")

        min_x = float("inf")
        max_x = float("-inf")
        min_z = float("inf")
        max_z = float("-inf")

        v_count = 0
        for (bx0, by0, bx1, by1) in boxes:
            x0 = bx0 - cx
            x1 = bx1 - cx
            # Map chip Y -> -Z para orientación estándar vista superior
            z_front = -(by0 - cy)
            z_back = -(by1 - cy)
            gz0, gz1 = (z_back, z_front) if z_back <= z_front else (z_front, z_back)
            if x0 < min_x: min_x = x0
            if x1 > max_x: max_x = x1
            if gz0 < min_z: min_z = gz0
            if gz1 > max_z: max_z = gz1
            add_box(pos_arr, idx_arr, x0, z0, gz0, x1, z1, gz1, v_count)
            v_count += 8

        pos_bytes = pos_arr.tobytes()
        idx_bytes = idx_arr.tobytes()

        pos_off = append_bin(pos_bytes)
        bv_pos = len(buffer_views)
        buffer_views.append({
            "buffer": 0,
            "byteOffset": pos_off,
            "byteLength": len(pos_bytes),
            "target": 34962,  # ARRAY_BUFFER
        })

        idx_off = append_bin(idx_bytes)
        bv_idx = len(buffer_views)
        buffer_views.append({
            "buffer": 0,
            "byteOffset": idx_off,
            "byteLength": len(idx_bytes),
            "target": 34963,  # ELEMENT_ARRAY_BUFFER
        })

        acc_pos = len(accessors)
        accessors.append({
            "bufferView": bv_pos,
            "componentType": 5126,  # FLOAT
            "count": v_count,
            "type": "VEC3",
            "min": [min_x, z0, min_z],
            "max": [max_x, z1, max_z],
        })

        acc_idx = len(accessors)
        accessors.append({
            "bufferView": bv_idx,
            "componentType": 5125,  # UNSIGNED_INT
            "count": len(idx_arr),
            "type": "SCALAR",
        })

        mat_idx = len(materials)
        materials.append({
            "name": f"mat_{name}",
            "pbrMetallicRoughness": {
                "baseColorFactor": color,
                "metallicFactor": metallic,
                "roughnessFactor": roughness,
            },
        })

        mesh_idx = len(meshes)
        meshes.append({
            "name": name,
            "primitives": [{
                "attributes": {"POSITION": acc_pos},
                "indices": acc_idx,
                "material": mat_idx,
            }],
        })

        nodes.append({
            "name": name,
            "mesh": mesh_idx,
        })
        print(f"  [{name:9s}] cajas={len(boxes):6d} | z=[{z0:+.2f}, {z1:+.2f}] um")

    # 1. Sustrato de silicio base
    add_layer_mesh(
        "substrate",
        [(bbox.left - 4.0, bbox.bottom - 4.0, bbox.right + 4.0, bbox.top + 4.0)],
        -2.20, -0.20,
        [0.10, 0.12, 0.16, 1.0], 0.20, 0.75,
    )

    # 2. Todas las capas reales del GDSII SKY130A
    for name, lnum, dnum, z0, height, color, metallic, roughness in SKY130_STACK:
        idx = ly.find_layer(lnum, dnum)
        if idx is None:
            continue
        reg = pya.Region(top.begin_shapes_rec(idx))
        reg.merge()
        boxes = []
        for poly in reg.each():
            for trap in poly.decompose_trapezoids():
                tb = trap.bbox()
                boxes.append((
                    tb.left * dbu,
                    tb.bottom * dbu,
                    tb.right * dbu,
                    tb.top * dbu,
                ))
        add_layer_mesh(name, boxes, z0, z0 + height, color, metallic, roughness)

    gltf = {
        "asset": {
            "version": "2.0",
            "generator": "DU8-SKY130 GDS-to-3D Exporter (klayout.db)",
        },
        "scene": 0,
        "scenes": [{"name": "DU8_SKY130", "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_chunks)}],
    }

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    json_pad = (4 - (len(json_bytes) % 4)) % 4
    if json_pad:
        json_bytes += b" " * json_pad

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    with open(glb_path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total_len))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
        f.write(bin_chunks)

    print(f"\n[OK] Modelo 3D generado: {glb_path} ({total_len / (1024*1024):.2f} MB)")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Uso: gds_to_3d.py entrada.gds salida.glb", file=sys.stderr)
        sys.exit(1)
    build_glb(sys.argv[1], sys.argv[2])
