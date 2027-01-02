"""Reads and writes .glb files: a list of facts (JSON), and one long block of bytes."""
import json
import struct

import numpy as np

KINDS = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, data):
        length = struct.unpack("<I", data[12:16])[0]
        self.facts = json.loads(data[20:20 + length])
        block = data[28 + length:]
        self.pieces = []
        for view in self.facts["bufferViews"]:
            start = view.get("byteOffset", 0)
            self.pieces.append(block[start:start + view["byteLength"]])

    def read(self, number):
        """One list of numbers, like all positions: a row for every point."""
        accessor = self.facts["accessors"][number]
        view = accessor["bufferView"]
        kind, width = np.dtype(KINDS[accessor["componentType"]]), SIZES[accessor["type"]]
        stride = self.facts["bufferViews"][view].get("byteStride", kind.itemsize * width)
        rows = np.ndarray((accessor["count"], width), kind, self.pieces[view], accessor.get("byteOffset", 0), (stride, kind.itemsize))
        return rows.copy()

    def add(self, values, is_index=False):
        values = np.ascontiguousarray(values)
        number = {"uint8": 5121, "uint16": 5123, "uint32": 5125, "float32": 5126}[values.dtype.name]
        width = values.shape[1] if values.ndim == 2 else 1
        self.facts["bufferViews"].append({"buffer": 0, "target": 34963 if is_index else 34962})
        self.pieces.append(values.tobytes())
        accessor = {"bufferView": len(self.pieces) - 1, "componentType": number, "count": len(values),
                    "type": {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}[width]}
        if number == 5126 and width == 3:
            accessor.update(min=values.min(0).tolist(), max=values.max(0).tolist())
        self.facts["accessors"].append(accessor)
        return len(self.facts["accessors"]) - 1

    def put_picture(self, name, picture, mime="image/jpeg"):
        """Replaces the picture with this name, or adds it. Returns the number of its texture."""
        numbers = {image["name"]: i for i, image in enumerate(self.facts["images"])}
        if name not in numbers:
            numbers[name] = len(self.facts["images"])
            self.facts["images"].append({"name": name, "mimeType": mime, "bufferView": len(self.pieces)})
            self.facts["bufferViews"].append({"buffer": 0})
            self.pieces.append(b"")
            self.facts["textures"].append({"source": numbers[name]})
        self.pieces[self.facts["images"][numbers[name]]["bufferView"]] = picture
        return next(i for i, texture in enumerate(self.facts["textures"]) if texture["source"] == numbers[name])

    def pack(self):
        self._throw_away_unused()
        block = b""
        for view, piece in zip(self.facts["bufferViews"], self.pieces):
            block += b"\0" * (-len(block) % 4)
            view["byteOffset"], view["byteLength"] = len(block), len(piece)
            block += piece
        block += b"\0" * (-len(block) % 4)
        self.facts["buffers"] = [{"byteLength": len(block)}]
        text = json.dumps(self.facts, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        return (struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(block)) + struct.pack("<I4s", len(text), b"JSON")
                + text + struct.pack("<I4s", len(block), b"BIN\0") + block)

    def _throw_away_unused(self):
        facts = self.facts
        used = [skin["inverseBindMatrices"] for skin in facts["skins"]]
        for mesh in facts["meshes"]:
            for part in mesh["primitives"]:
                used += [part["indices"], *part["attributes"].values()]
                for target in part.get("targets", []):
                    used += target.values()
        accessors = {old: new for new, old in enumerate(sorted(set(used)))}
        facts["accessors"] = [facts["accessors"][old] for old in accessors]
        for skin in facts["skins"]:
            skin["inverseBindMatrices"] = accessors[skin["inverseBindMatrices"]]
        for mesh in facts["meshes"]:
            for part in mesh["primitives"]:
                part["indices"] = accessors[part["indices"]]
                part["attributes"] = {name: accessors[i] for name, i in part["attributes"].items()}
                part["targets"] = [{name: accessors[i] for name, i in target.items()} for target in part.get("targets", [])]
        holders = facts["accessors"] + facts["images"]
        views = {old: new for new, old in enumerate(sorted({holder["bufferView"] for holder in holders}))}
        for holder in holders:
            holder["bufferView"] = views[holder["bufferView"]]
        facts["bufferViews"] = [facts["bufferViews"][old] for old in views]
        self.pieces = [self.pieces[old] for old in views]
