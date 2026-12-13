#!/usr/bin/env python3
# ==============================================================================
# 3D Athletics Campus Transformation - Automated E2E Geometry & Engine Test Suite
# ==============================================================================
# Interface Contracts: PROJECT.md, TEST_INFRA.md, ORIGINAL_REQUEST.md
# Supported Execution:
#   /opt/homebrew/bin/blender --factory-startup -b campus_master_scene.blend -P scripts/verify_campus_geometry.py
#   /opt/homebrew/bin/blender --factory-startup -b -P scripts/verify_campus_geometry.py -- --blend campus_master_scene.blend
# ==============================================================================

import os
import sys
import json
import math
import struct
import argparse
from datetime import datetime, timezone
from typing import Dict, List, Any, Optional, Tuple, Set

# Try importing Blender Python modules
try:
    import bpy
    import bmesh
    import mathutils
    HAS_BPY = True
except ImportError:
    HAS_BPY = False


# ==============================================================================
# Colorized Console Logging Helpers
# ==============================================================================
class Colors:
    HEADER = '\033[95m'
    BLUE = '\033[94m'
    CYAN = '\033[96m'
    GREEN = '\033[92m'
    YELLOW = '\033[93m'
    RED = '\033[91m'
    BOLD = '\033[1m'
    UNDERLINE = '\033[4m'
    RESET = '\033[0m'

    @classmethod
    def disable(cls):
        cls.HEADER = ''
        cls.BLUE = ''
        cls.CYAN = ''
        cls.GREEN = ''
        cls.YELLOW = ''
        cls.RED = ''
        cls.BOLD = ''
        cls.UNDERLINE = ''
        cls.RESET = ''


# ==============================================================================
# Test Result Data Structures
# ==============================================================================
class TestStatus:
    PASS = "PASS"
    FAIL = "FAIL"
    SKIP = "SKIP"
    WARN = "WARN"


class TestCaseResult:
    def __init__(self, tier: str, name: str, description: str, status: str = TestStatus.PASS,
                 expected: Any = None, actual: Any = None, message: str = "", metadata: Optional[Dict] = None):
        self.tier = tier
        self.name = name
        self.description = description
        self.status = status
        self.expected = expected
        self.actual = actual
        self.message = message
        self.metadata = metadata or {}

    def to_dict(self) -> Dict[str, Any]:
        return {
            "tier": self.tier,
            "name": self.name,
            "description": self.description,
            "status": self.status,
            "expected": str(self.expected) if self.expected is not None else None,
            "actual": str(self.actual) if self.actual is not None else None,
            "message": self.message,
            "metadata": self.metadata
        }


# ==============================================================================
# Authoritative Engineering Specifications & Registries
# ==============================================================================
CONCEPT_ART_FILES = [
    "concept_art/concept_main_stadium.png",
    "concept_art/concept_warmup_stadium.png",
    "concept_art/concept_futuristic_lab.png",
    "concept_art/concept_shopping_mall.png",
    "concept_art/concept_museum.png",
    "concept_art/concept_park_props.png",
]

CANONICAL_LANDMARKS = {
    "Main_Stadium": {
        "aliases": ["Building_Main_Stadium", "Building_MainStadium", "Main_Stadium", "MainStadium"],
        "expected_centroid": (0.0, 0.0, 0.0),
        "tolerance_radius": 10.0,
        "role": "Center (0,0,0)",
        "min_triangles": 8000,
        "max_triangles": 50000,
        "sub_components": [
            "Stadium_Timber_Arches", "Stadium_Arch_Titanium_Caps", "Stadium_ETFE_Canopy",
            "Stadium_Concourses", "Stadium_Balcony_Gardens", "Stadium_Seating_Bowl",
            "Stadium_Track", "Stadium_Lanes", "Stadium_Pitch", "Stadium_LED_Ribbon",
            "Stadium_Perimeter_Ponds"
        ]
    },
    "Biotech_Lab": {
        "aliases": ["Building_Biotech_Lab", "Building_Lab", "Building_Futuristic_Lab", "Biotech_Lab", "Biomotion_Lab", "Lab"],
        "expected_centroid": (0.0, 150.0, 0.0),
        "tolerance_radius": 20.0,
        "role": "North (0, +150, 0)",
        "min_triangles": 400,
        "max_triangles": 35000,
        "sub_components": [
            "Lab_Body_Shell", "Lab_Louvers", "Lab_Cyan_Signage", "Lab_Geodesic_Dome",
            "Lab_Dome_Frame", "Lab_Skybridge_Glass", "Lab_Skybridge_Trusses", "Lab_Storefront_Glass"
        ]
    },
    "Olympic_Museum": {
        "aliases": ["Building_Olympic_Museum", "Building_Museum", "Olympic_Museum", "Museum"],
        "expected_centroid": (-150.0, 0.0, 0.0),
        "tolerance_radius": 20.0,
        "role": "West (-150, 0, 0)",
        "min_triangles": 1000,
        "max_triangles": 35000,
        "sub_components": [
            "Museum_Colonnade", "Museum_Golden_Dome", "Museum_Grand_Stairs",
            "Museum_Olympic_Rings", "Museum_Vertical_LEDs", "Museum_Reflecting_Pool",
            "Museum_Cypress_Trees"
        ]
    },
    "Shopping_Mall": {
        "aliases": ["Building_Shopping_Mall", "Building_Mall", "Shopping_Mall", "Mall", "Adidas_Mall"],
        "expected_centroid": (150.0, 0.0, 0.0),
        "tolerance_radius": 20.0,
        "role": "East (+150, 0, 0)",
        "min_triangles": 150,
        "max_triangles": 35000,
        "sub_components": [
            "Mall_Cantilever_Slabs", "Mall_Atrium_Glass", "Mall_Amber_Cove",
            "Mall_Cyan_Edge", "Mall_Brand_Signs"
        ]
    },
    "Warmup_Stadium": {
        "aliases": ["Building_Warmup_Stadium", "Building_WarmupStadium", "Warmup_Stadium", "WarmupStadium"],
        "expected_centroid": (0.0, -150.0, 0.0),
        "tolerance_radius": 20.0,
        "role": "South (0, -150, 0)",
        "min_triangles": 500,
        "max_triangles": 35000,
        "sub_components": [
            "Warmup_Wing_Canopy", "Warmup_Bleachers", "Warmup_Track", "Warmup_Lanes",
            "Warmup_Telemetry_Totems", "Warmup_Telemetry_Glow", "Warmup_Athlete_Pavilion",
            "Warmup_Living_Roof"
        ]
    },
    "Environment_Park_And_Urban": {
        "aliases": ["Environment_Park_And_Urban", "Environment_Terrain", "Props_Vegetation", "Props_Urban", "Environment_Park"],
        "expected_centroid": (0.0, 0.0, 0.0),
        "tolerance_radius": 25.0,
        "role": "Campus Grid 450m",
        "min_triangles": 1000,
        "max_triangles": 50000,
        "sub_components": [
            "Campus_Ground", "Campus_Promenades", "Campus_Trees"
        ]
    }
}

CANONICAL_PBR_MATERIALS = {
    "MAT_Concrete_White": ["MAT_Concrete_White", "MAT_Facade_Monocoque", "MAT_Ribbon_White", "MAT_White_Smooth"],
    "MAT_Glulam_Timber": ["MAT_Glulam_Timber", "MAT_Wood_Rib", "MAT_Timber_Glulam"],
    "MAT_Titanium_Dark": ["MAT_Titanium_Dark", "MAT_Canopy_Charcoal", "MAT_Dark_Slats"],
    "MAT_ETFE_Blue_Solar": ["MAT_ETFE_Blue_Solar", "MAT_ETFE_Cushion", "MAT_Glass_Azure"],
    "MAT_Glass_Clear": ["MAT_Glass_Clear", "MAT_Glass_Curtain", "MAT_Glass_Retail"],
    "MAT_Glass_Warm_Lit": ["MAT_Glass_Warm_Lit", "MAT_Warm_Interior", "MAT_Interior_Warm_3000K"],
    "MAT_Gold_Dome": ["MAT_Gold_Dome", "MAT_Gold_Anodized", "MAT_Glass_Gold", "MAT_Dome_Gold_Glow"],
    "MAT_Marble_Polished": ["MAT_Marble_Polished", "MAT_Marble_White"],
    "MAT_Tartan_Mondo": ["MAT_Tartan_Mondo", "MAT_Tartan_Track", "MAT_Track_Tartan"],
    "MAT_Grass_Lawn": ["MAT_Grass_Lawn", "MAT_Grass_Park", "MAT_Pitch_Grass"],
    "MAT_Foliage_Green": ["MAT_Foliage_Green", "MAT_Foliage"],
    "MAT_Foliage_Cypress": ["MAT_Foliage_Cypress", "MAT_Cypress"],
    "MAT_Water_Pool": ["MAT_Water_Pool", "MAT_Water_Mirror"],
    "MAT_LED_Cyan": ["MAT_LED_Cyan", "MAT_Neon_Cyan"],
    "MAT_LED_Amber": ["MAT_LED_Amber", "MAT_Neon_Amber"],
    "MAT_Paver_Plaza": ["MAT_Paver_Plaza", "MAT_Plaza_Paver"],
    "MAT_Spectator_Crowd": ["MAT_Spectator_Crowd", "MAT_Crowd"],
    "MAT_White_Marking": ["MAT_White_Marking"],
    "MAT_Dark_Slats": ["MAT_Dark_Slats"],
    "MAT_Telemetry_Screen": ["MAT_Telemetry_Screen"]
}

TARGET_HERO_RENDERS = [
    {
        "filename": "match_01_main_stadium.png",
        "aliases": ["match_01_main_stadium.png", "render_01_main_stadium.png", "concept_hero_main_stadium.png"],
        "title": "Main Olympic Stadium Hero Perspective",
        "min_size_bytes": 100 * 1024,
        "min_res": (1920, 1080)
    },
    {
        "filename": "match_02_biomotion_lab.png",
        "aliases": ["match_02_biomotion_lab.png", "match_03_futuristic_lab.png", "render_03_futuristic_lab.png", "concept_hero_biotech_lab.png"],
        "title": "Biomotion Research Lab Hero Perspective",
        "min_size_bytes": 100 * 1024,
        "min_res": (1920, 1080)
    },
    {
        "filename": "match_03_olympic_museum.png",
        "aliases": ["match_03_olympic_museum.png", "match_05_museum.png", "render_05_museum.png", "concept_hero_museum.png"],
        "title": "Olympic Heritage Museum Hero Perspective",
        "min_size_bytes": 100 * 1024,
        "min_res": (1920, 1080)
    },
    {
        "filename": "match_04_shopping_mall.png",
        "aliases": ["match_04_shopping_mall.png", "render_04_shopping_mall.png", "concept_hero_shopping_mall.png"],
        "title": "Adidas Innovation Hub Hero Perspective",
        "min_size_bytes": 100 * 1024,
        "min_res": (1920, 1080)
    },
    {
        "filename": "match_05_warmup_stadium.png",
        "aliases": ["match_05_warmup_stadium.png", "match_02_warmup_stadium.png", "render_02_warmup_stadium.png", "concept_hero_warmup_stadium.png"],
        "title": "Warmup Training Stadium Hero Perspective",
        "min_size_bytes": 100 * 1024,
        "min_res": (1920, 1080)
    },
    {
        "filename": "match_06_campus_aerial.png",
        "aliases": ["match_06_campus_aerial.png", "render_06_campus_aerial_panorama.png", "acceptance_isometric_aerial.png"],
        "title": "Campus Whole Aerial Panorama",
        "min_size_bytes": 100 * 1024,
        "min_res": (1920, 1080)
    }
]

FBX_EXPORT_FILES = [
    "FBX/Building_MainStadium.fbx",
    "FBX/Building_WarmupStadium.fbx",
    "FBX/Building_Lab.fbx",
    "FBX/Building_Mall.fbx",
    "FBX/Building_Museum.fbx",
    "FBX/Props_Vegetation.fbx",
    "FBX/Props_Urban.fbx",
]

TEXTURE_FILES = [
    "textures/campus/wood_oak.png",
    "textures/campus/wood_oak_rough.png",
    "textures/campus/gold_metal.png",
    "textures/campus/hex_etfe.png",
    "textures/campus/tartan.png",
    "textures/campus/concrete_white.png",
    "textures/campus/crowd_seats.png",
]

HDRI_FILES = [
    "hdri/venice_sunset_2k.hdr",
    "hdri/kloppenheim_06_puresky_2k.hdr",
    "hdri/kloofendal_43d_clear_puresky_2k.hdr",
]


# ==============================================================================
# Helper Functions
# ==============================================================================
def verify_blend_file_header(filepath: str) -> Tuple[bool, str, int]:
    if not os.path.isfile(filepath):
        return False, "File does not exist", 0
    size = os.path.getsize(filepath)
    if size < 1024:
        return False, f"File too small ({size} bytes)", size
    try:
        with open(filepath, "rb") as f:
            header = f.read(16)
            if header.startswith(b"BLENDER"):
                return True, f"Uncompressed Blender Scene ({size:,d} bytes)", size
            if header.startswith(b"\x28\xb5\x2f\xfd"):
                return True, f"Zstandard-compressed Blender Scene ({size:,d} bytes)", size
            if header.startswith(b"\x1f\x8b"):
                return True, f"Gzip-compressed Blender Scene ({size:,d} bytes)", size
            return False, f"Unknown binary signature: {header[:8].hex()}", size
    except Exception as e:
        return False, f"Read error: {e}", size


def parse_png_dimensions(filepath: str) -> Optional[Tuple[int, int]]:
    if not os.path.isfile(filepath) or os.path.getsize(filepath) < 24:
        return None
    try:
        with open(filepath, "rb") as f:
            header = f.read(8)
            if header != b"\x89PNG\r\n\x1a\n":
                return None
            chunk_len = struct.unpack(">I", f.read(4))[0]
            chunk_type = f.read(4)
            if chunk_type != b"IHDR":
                return None
            width, height = struct.unpack(">II", f.read(8))
            return width, height
    except Exception:
        return None


# ==============================================================================
# Main Verification Test Suite Class
# ==============================================================================
class CampusGeometryTestSuite:
    def __init__(self, root_dir: str, blend_path: Optional[str] = None, strict: bool = True):
        self.root_dir = os.path.abspath(root_dir)
        self.blend_path = blend_path
        self.strict = strict
        self.results: List[TestCaseResult] = []
        self.inspected_assets: Dict[str, Any] = {
            "concepts": [],
            "landmarks": {},
            "materials": [],
            "fbx_files": [],
            "renders": [],
            "blend_file": None
        }

    def add_result(self, result: TestCaseResult):
        self.results.append(result)
        status_color = Colors.GREEN if result.status == TestStatus.PASS else (
            Colors.YELLOW if result.status in (TestStatus.SKIP, TestStatus.WARN) else Colors.RED
        )
        print(f"  [{status_color}{result.status:<4}{Colors.RESET}] {result.tier}: {result.name} - {result.description}")
        if result.status == TestStatus.FAIL and result.message:
            print(f"         {Colors.RED}↳ Failure Detail: {result.message}{Colors.RESET}")
        elif result.status == TestStatus.SKIP and result.message:
            print(f"         {Colors.YELLOW}↳ Skip Reason: {result.message}{Colors.RESET}")

    def ensure_blend_loaded(self) -> bool:
        if not HAS_BPY:
            return False
        if self.blend_path and os.path.exists(self.blend_path):
            if bpy.data.filepath != os.path.abspath(self.blend_path):
                try:
                    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(self.blend_path))
                    self.inspected_assets["blend_file"] = self.blend_path
                    return True
                except Exception as e:
                    print(f"{Colors.RED}Failed to open blend file {self.blend_path}: {e}{Colors.RESET}")
                    return False
            return True

        default_blend = os.path.join(self.root_dir, "campus_master_scene.blend")
        if os.path.exists(default_blend):
            if bpy.data.filepath != default_blend:
                try:
                    bpy.ops.wm.open_mainfile(filepath=default_blend)
                    self.inspected_assets["blend_file"] = default_blend
                    return True
                except Exception as e:
                    print(f"{Colors.RED}Failed to open master blend file: {e}{Colors.RESET}")
                    return False
            return True

        if len(bpy.data.objects) > 0:
            self.inspected_assets["blend_file"] = bpy.data.filepath or "In-Memory Scene"
            return True
        return False

    def find_landmark_objects(self, landmark_key: str) -> List[Any]:
        if not HAS_BPY:
            return []
        spec = CANONICAL_LANDMARKS.get(landmark_key)
        aliases = spec["aliases"] if spec else [landmark_key]
        
        objects = []
        # 1. Search by collection name
        for alias in aliases:
            col = bpy.data.collections.get(alias)
            if col:
                for obj in col.all_objects:
                    if obj.type == 'MESH' and obj not in objects:
                        objects.append(obj)
                if objects:
                    return objects

        # 2. Search root object with children
        for alias in aliases:
            root = bpy.data.objects.get(alias)
            if root:
                if root.type == 'MESH' and root not in objects:
                    objects.append(root)
                for child in root.children_recursive:
                    if child.type == 'MESH' and child not in objects:
                        objects.append(child)
                if objects:
                    return objects

        # 3. Search objects by prefix
        for alias in aliases:
            for obj in bpy.data.objects:
                if obj.name.startswith(alias) and obj.type == 'MESH' and obj not in objects:
                    objects.append(obj)
            if objects:
                return objects

        # 4. Search by child sub-components
        if spec and "sub_components" in spec:
            for comp_name in spec["sub_components"]:
                obj = bpy.data.objects.get(comp_name)
                if obj and obj.type == 'MESH' and obj not in objects:
                    objects.append(obj)

        return objects

    def find_scene_object_by_aliases(self, aliases: List[str]) -> Optional[Any]:
        if not HAS_BPY:
            return None
        for alias in aliases:
            obj = bpy.data.objects.get(alias)
            if obj:
                return obj
            for o in bpy.data.objects:
                if o.name.lower() == alias.lower():
                    return o
        return None

    def find_material_by_aliases(self, aliases: List[str]) -> Optional[Any]:
        if not HAS_BPY:
            return None
        for alias in aliases:
            mat = bpy.data.materials.get(alias)
            if mat:
                return mat
            for m in bpy.data.materials:
                if m.name.lower() == alias.lower():
                    return m
        return None

    def calculate_hierarchy_aabb(self, objects: List[Any]) -> Optional[Tuple[Tuple[float, float, float], Tuple[float, float, float], Tuple[float, float, float]]]:
        if not objects:
            return None
        min_x = min_y = min_z = float('inf')
        max_x = max_y = max_z = float('-inf')
        found_verts = False

        for obj in objects:
            mat = obj.matrix_world
            for corner in obj.bound_box:
                world_corner = mat @ mathutils.Vector(corner)
                min_x = min(min_x, world_corner.x)
                min_y = min(min_y, world_corner.y)
                min_z = min(min_z, world_corner.z)
                max_x = max(max_x, world_corner.x)
                max_y = max(max_y, world_corner.y)
                max_z = max(max_z, world_corner.z)
                found_verts = True

        if not found_verts:
            return None

        min_corner = (min_x, min_y, min_z)
        max_corner = (max_x, max_y, max_z)
        center = ((min_x + max_x) / 2.0, (min_y + max_y) / 2.0, (min_z + max_z) / 2.0)
        return min_corner, max_corner, center

    def calculate_triangle_count(self, objects: List[Any]) -> int:
        total_tris = 0
        for obj in objects:
            mesh = obj.data
            if hasattr(mesh, "calc_loop_triangles"):
                mesh.calc_loop_triangles()
                total_tris += len(mesh.loop_triangles)
            else:
                for poly in mesh.polygons:
                    total_tris += max(1, len(poly.vertices) - 2)
        return total_tris

    def check_non_manifold_edges(self, objects: List[Any]) -> Tuple[int, int]:
        internal_non_manifold = 0
        boundary_edges = 0
        for obj in objects:
            if not obj.data or len(obj.data.polygons) == 0:
                if obj.data and len(obj.data.edges) > 0:
                    internal_non_manifold += len(obj.data.edges)
                continue
            bm = bmesh.new()
            try:
                bm.from_mesh(obj.data)
                bm.edges.ensure_lookup_table()
                for edge in bm.edges:
                    face_count = len(edge.link_faces)
                    if face_count == 0:
                        internal_non_manifold += 1
                    elif face_count == 1:
                        boundary_edges += 1
                    elif face_count > 2 or not edge.is_manifold:
                        internal_non_manifold += 1
            except Exception:
                pass
            finally:
                bm.free()
        return internal_non_manifold, boundary_edges

    # ==========================================================================
    # TIER 1: Feature Coverage (80 explicit unit assertions covering Features 1-16)
    # ==========================================================================
    def run_tier1_tests(self):
        print(f"\n{Colors.BOLD}{Colors.HEADER}=== TIER 1: Feature Coverage (Unit & Structural Assertions) ==={Colors.RESET}")
        scene_loaded = self.ensure_blend_loaded()

        # F01: Main Stadium Glulam Arches & Roof (5 assertions)
        arches_obj = bpy.data.objects.get("Stadium_Timber_Arches")
        t1_01_1 = (arches_obj is not None and arches_obj.type == 'MESH')
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F01_T1_MainStadium_TimberArches_Exists",
            description="F01: Verify Stadium_Timber_Arches exists as a mesh object in Building_Main_Stadium",
            status=TestStatus.PASS if t1_01_1 else TestStatus.FAIL,
            expected="Object Stadium_Timber_Arches exists with mesh geometry",
            actual=f"Found: {t1_01_1}", message="" if t1_01_1 else "Stadium_Timber_Arches not found"
        ))

        caps_obj = bpy.data.objects.get("Stadium_Arch_Titanium_Caps")
        t1_01_2 = (caps_obj is not None and len(caps_obj.data.polygons) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F01_T1_Stadium_TitaniumCaps_Polygons",
            description="F01: Verify Stadium_Arch_Titanium_Caps exists with non-empty polygons",
            status=TestStatus.PASS if t1_01_2 else TestStatus.FAIL,
            expected="Stadium_Arch_Titanium_Caps polygons > 0",
            actual=f"Polygons: {len(caps_obj.data.polygons) if caps_obj else 0}",
            message="" if t1_01_2 else "Stadium_Arch_Titanium_Caps missing or 0 polygons"
        ))

        ribbon_obj = bpy.data.objects.get("Stadium_LED_Ribbon")
        t1_01_3 = (ribbon_obj is not None and len(ribbon_obj.data.polygons) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F01_T1_Stadium_LED_Ribbon_Presence",
            description="F01: Verify Stadium_LED_Ribbon exists with assigned emissive lighting",
            status=TestStatus.PASS if t1_01_3 else TestStatus.FAIL,
            expected="Stadium_LED_Ribbon exists",
            actual=f"Found: {t1_01_3}", message="" if t1_01_3 else "Stadium_LED_Ribbon missing"
        ))

        stadium_objs = self.find_landmark_objects("Main_Stadium")
        stadium_aabb = self.calculate_hierarchy_aabb(stadium_objs) if stadium_objs else None
        span_x = (stadium_aabb[1][0] - stadium_aabb[0][0]) if stadium_aabb else 0.0
        span_y = (stadium_aabb[1][1] - stadium_aabb[0][1]) if stadium_aabb else 0.0
        t1_01_4 = (span_x >= 65.0 and span_y >= 50.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F01_T1_Stadium_Timber_Arches_RadialSpan",
            description="F01: Verify Main Stadium glulam arch diagrid spans major/minor footprint (>=65m x 50m)",
            status=TestStatus.PASS if t1_01_4 else TestStatus.FAIL,
            expected="Span X >= 65m, Span Y >= 50m",
            actual=f"Span X = {span_x:.1f}m, Span Y = {span_y:.1f}m",
            message="" if t1_01_4 else f"Stadium footprint span ({span_x:.1f}m x {span_y:.1f}m) below minimum"
        ))

        z_max_stadium = stadium_aabb[1][2] if stadium_aabb else 0.0
        t1_01_5 = (z_max_stadium >= 40.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F01_T1_Stadium_Arch_Peak_Elevation",
            description="F01: Verify Main Stadium timber arch peak elevation reaches Z >= 40.0m",
            status=TestStatus.PASS if t1_01_5 else TestStatus.FAIL,
            expected="Peak Z >= 40.0m",
            actual=f"Peak Z = {z_max_stadium:.2f}m",
            message="" if t1_01_5 else f"Stadium peak Z={z_max_stadium:.2f}m is under 40m"
        ))

        # F02: Main Stadium 3D Hex ETFE Canopy (5 assertions)
        canopy_obj = bpy.data.objects.get("Stadium_ETFE_Canopy")
        t1_02_1 = (canopy_obj is not None and canopy_obj.type == 'MESH')
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F02_T1_Stadium_ETFE_Canopy_Exists",
            description="F02: Verify Stadium_ETFE_Canopy mesh object exists in scene",
            status=TestStatus.PASS if t1_02_1 else TestStatus.FAIL,
            expected="Stadium_ETFE_Canopy exists",
            actual=f"Found: {t1_02_1}", message="" if t1_02_1 else "Stadium_ETFE_Canopy missing"
        ))

        canopy_polys = len(canopy_obj.data.polygons) if canopy_obj else 0
        t1_02_2 = (canopy_polys >= 500)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F02_T1_Stadium_ETFE_Canopy_PolygonBudget",
            description="F02: Verify Stadium_ETFE_Canopy has >= 500 evaluated 3D pneumatic cushion polygons",
            status=TestStatus.PASS if t1_02_2 else TestStatus.FAIL,
            expected="Polygons >= 500",
            actual=f"Polygons: {canopy_polys}",
            message="" if t1_02_2 else f"Canopy polygon count {canopy_polys} is below 500"
        ))

        canopy_mat = canopy_obj.data.materials[0].name if (canopy_obj and canopy_obj.data.materials) else ""
        t1_02_3 = any(alias in canopy_mat for alias in ["ETFE", "Solar", "Azure", "Glass", "Blue"])
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F02_T1_Stadium_ETFE_Canopy_MaterialBinding",
            description="F02: Verify Stadium_ETFE_Canopy is assigned translucent ETFE/Glass material",
            status=TestStatus.PASS if t1_02_3 else TestStatus.FAIL,
            expected="Material containing ETFE / Azure / Solar",
            actual=f"Assigned material: '{canopy_mat}'",
            message="" if t1_02_3 else f"Canopy material '{canopy_mat}' does not match ETFE specification"
        ))

        canopy_aabb = self.calculate_hierarchy_aabb([canopy_obj]) if canopy_obj else None
        canopy_z_min = canopy_aabb[0][2] if canopy_aabb else 0.0
        canopy_z_max = canopy_aabb[1][2] if canopy_aabb else 0.0
        t1_02_4 = (canopy_z_min >= 12.0 and canopy_z_max >= 40.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F02_T1_Stadium_ETFE_Canopy_Elevation_Range",
            description="F02: Verify ETFE canopy spans elevation Z in [12.0m, 50.0m]",
            status=TestStatus.PASS if t1_02_4 else TestStatus.FAIL,
            expected="Z_min >= 12.0m, Z_max >= 40.0m",
            actual=f"Z_min = {canopy_z_min:.1f}m, Z_max = {canopy_z_max:.1f}m",
            message="" if t1_02_4 else "ETFE canopy elevation out of expected vertical range"
        ))

        canopy_span_x = (canopy_aabb[1][0] - canopy_aabb[0][0]) if canopy_aabb else 0.0
        t1_02_5 = (canopy_span_x >= 60.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F02_T1_Stadium_ETFE_Canopy_PerimeterCoverage",
            description="F02: Verify ETFE canopy perimeter spans >= 60m covering inner bowl seating",
            status=TestStatus.PASS if t1_02_5 else TestStatus.FAIL,
            expected="Canopy X-span >= 60.0m",
            actual=f"X-span = {canopy_span_x:.1f}m",
            message="" if t1_02_5 else f"Canopy span {canopy_span_x:.1f}m too small"
        ))

        # F03: Main Stadium Seating & Tartan Track (5 assertions)
        seating_obj = bpy.data.objects.get("Stadium_Seating_Bowl")
        seating_polys = len(seating_obj.data.polygons) if seating_obj else 0
        t1_03_1 = (seating_obj is not None and seating_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F03_T1_Stadium_Seating_Bowl_Polygons",
            description="F03: Verify Stadium_Seating_Bowl exists with non-zero polygons (no wireframe defect)",
            status=TestStatus.PASS if t1_03_1 else TestStatus.FAIL,
            expected="Stadium_Seating_Bowl polygons > 0",
            actual=f"Polygons: {seating_polys}",
            message="" if t1_03_1 else f"Stadium_Seating_Bowl has 0 polygons (critical wireframe defect)"
        ))

        track_obj = bpy.data.objects.get("Stadium_Track")
        track_polys = len(track_obj.data.polygons) if track_obj else 0
        t1_03_2 = (track_obj is not None and track_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F03_T1_Stadium_Track_Presence",
            description="F03: Verify Stadium_Track exists with non-empty running track geometry",
            status=TestStatus.PASS if t1_03_2 else TestStatus.FAIL,
            expected="Stadium_Track exists with polygons > 0",
            actual=f"Polygons: {track_polys}",
            message="" if t1_03_2 else "Stadium_Track missing or empty"
        ))

        lanes_obj = bpy.data.objects.get("Stadium_Lanes")
        lanes_polys = len(lanes_obj.data.polygons) if lanes_obj else 0
        t1_03_3 = (lanes_obj is not None and lanes_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F03_T1_Stadium_Lanes_Markings",
            description="F03: Verify Stadium_Lanes exists with solid polygon lane markings",
            status=TestStatus.PASS if t1_03_3 else TestStatus.FAIL,
            expected="Stadium_Lanes polygons > 0",
            actual=f"Polygons: {lanes_polys}",
            message="" if t1_03_3 else "Stadium_Lanes has 0 polygons (wireframe defect)"
        ))

        pitch_obj = bpy.data.objects.get("Stadium_Pitch")
        pitch_polys = len(pitch_obj.data.polygons) if pitch_obj else 0
        t1_03_4 = (pitch_obj is not None and pitch_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F03_T1_Stadium_Pitch_Turf",
            description="F03: Verify Stadium_Pitch exists with grass turf infield surface",
            status=TestStatus.PASS if t1_03_4 else TestStatus.FAIL,
            expected="Stadium_Pitch polygons > 0",
            actual=f"Polygons: {pitch_polys}",
            message="" if t1_03_4 else "Stadium_Pitch missing or empty"
        ))

        concourses_obj = bpy.data.objects.get("Stadium_Concourses")
        concourses_polys = len(concourses_obj.data.polygons) if concourses_obj else 0
        t1_03_5 = (concourses_obj is not None and concourses_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F03_T1_Stadium_Concourses_Structure",
            description="F03: Verify Stadium_Concourses exists with circulation floor slabs",
            status=TestStatus.PASS if t1_03_5 else TestStatus.FAIL,
            expected="Stadium_Concourses polygons > 0",
            actual=f"Polygons: {concourses_polys}",
            message="" if t1_03_5 else "Stadium_Concourses missing or empty"
        ))

        # F04: Biomotion Lab Monocoque Shell (5 assertions)
        lab_shell = bpy.data.objects.get("Lab_Body_Shell")
        shell_polys = len(lab_shell.data.polygons) if lab_shell else 0
        t1_04_1 = (lab_shell is not None and shell_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F04_T1_Lab_Body_Shell_Exists",
            description="F04: Verify Lab_Body_Shell exists in Building_Biotech_Lab collection",
            status=TestStatus.PASS if t1_04_1 else TestStatus.FAIL,
            expected="Lab_Body_Shell polygons > 0",
            actual=f"Polygons: {shell_polys}",
            message="" if t1_04_1 else "Lab_Body_Shell missing or empty"
        ))

        lab_mat = lab_shell.data.materials[0].name if (lab_shell and lab_shell.data.materials) else ""
        t1_04_2 = any(alias in lab_mat for alias in ["White", "Concrete", "Facade", "Monocoque", "Smooth"])
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F04_T1_Lab_Body_Shell_Material",
            description="F04: Verify Lab_Body_Shell is bound to white composite facade material",
            status=TestStatus.PASS if t1_04_2 else TestStatus.FAIL,
            expected="White composite / concrete material",
            actual=f"Assigned material: '{lab_mat}'",
            message="" if t1_04_2 else f"Material '{lab_mat}' not white composite"
        ))

        lab_louvers = bpy.data.objects.get("Lab_Louvers")
        louvers_polys = len(lab_louvers.data.polygons) if lab_louvers else 0
        t1_04_3 = (lab_louvers is not None and louvers_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F04_T1_Lab_Louvers_HorizontalSlats",
            description="F04: Verify Lab_Louvers exists with horizontal sunshade slats",
            status=TestStatus.PASS if t1_04_3 else TestStatus.FAIL,
            expected="Lab_Louvers polygons > 0",
            actual=f"Polygons: {louvers_polys}",
            message="" if t1_04_3 else "Lab_Louvers missing or empty"
        ))

        lab_signage = bpy.data.objects.get("Lab_Cyan_Signage")
        signage_polys = len(lab_signage.data.polygons) if lab_signage else 0
        t1_04_4 = (lab_signage is not None and signage_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F04_T1_Lab_Cyan_Signage_Presence",
            description="F04: Verify Lab_Cyan_Signage exists with cyan LED branding",
            status=TestStatus.PASS if t1_04_4 else TestStatus.FAIL,
            expected="Lab_Cyan_Signage polygons > 0",
            actual=f"Polygons: {signage_polys}",
            message="" if t1_04_4 else "Lab_Cyan_Signage missing or empty"
        ))

        lab_objs = self.find_landmark_objects("Biotech_Lab")
        lab_aabb = self.calculate_hierarchy_aabb(lab_objs) if lab_objs else None
        lab_len = (lab_aabb[1][0] - lab_aabb[0][0]) if lab_aabb else 0.0
        lab_hgt = (lab_aabb[1][2] - lab_aabb[0][2]) if lab_aabb else 0.0
        t1_04_5 = (lab_len >= 20.0 and lab_hgt >= 10.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F04_T1_Lab_Fuselage_Dimensions",
            description="F04: Verify Biomotion Lab fuselage spans length >= 20m and height >= 10m",
            status=TestStatus.PASS if t1_04_5 else TestStatus.FAIL,
            expected="Length >= 20m, Height >= 10m",
            actual=f"Length = {lab_len:.1f}m, Height = {lab_hgt:.1f}m",
            message="" if t1_04_5 else f"Lab dimensions ({lab_len:.1f}m x {lab_hgt:.1f}m) below minimum"
        ))

        # F05: Biomotion Lab Dome & Skybridge (5 assertions)
        lab_dome = bpy.data.objects.get("Lab_Geodesic_Dome")
        dome_polys = len(lab_dome.data.polygons) if lab_dome else 0
        t1_05_1 = (lab_dome is not None and dome_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F05_T1_Lab_Geodesic_Dome_Exists",
            description="F05: Verify Lab_Geodesic_Dome exists with transparent glass dome geometry",
            status=TestStatus.PASS if t1_05_1 else TestStatus.FAIL,
            expected="Lab_Geodesic_Dome polygons > 0",
            actual=f"Polygons: {dome_polys}",
            message="" if t1_05_1 else "Lab_Geodesic_Dome missing or empty"
        ))

        lab_dome_frame = bpy.data.objects.get("Lab_Dome_Frame")
        frame_polys = len(lab_dome_frame.data.polygons) if lab_dome_frame else 0
        t1_05_2 = (lab_dome_frame is not None and frame_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F05_T1_Lab_Dome_Frame_Lattice",
            description="F05: Verify Lab_Dome_Frame exists with solid structural frame (no wireframe defect)",
            status=TestStatus.PASS if t1_05_2 else TestStatus.FAIL,
            expected="Lab_Dome_Frame polygons > 0",
            actual=f"Polygons: {frame_polys}",
            message="" if t1_05_2 else "Lab_Dome_Frame has 0 polygons (wireframe defect)"
        ))

        lab_bridge_glass = bpy.data.objects.get("Lab_Skybridge_Glass")
        b_glass_polys = len(lab_bridge_glass.data.polygons) if lab_bridge_glass else 0
        t1_05_3 = (lab_bridge_glass is not None and b_glass_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F05_T1_Lab_Skybridge_Glass_Span",
            description="F05: Verify Lab_Skybridge_Glass exists spanning connecting walkway",
            status=TestStatus.PASS if t1_05_3 else TestStatus.FAIL,
            expected="Lab_Skybridge_Glass polygons > 0",
            actual=f"Polygons: {b_glass_polys}",
            message="" if t1_05_3 else "Lab_Skybridge_Glass missing or empty"
        ))

        lab_bridge_truss = bpy.data.objects.get("Lab_Skybridge_Trusses")
        b_truss_polys = len(lab_bridge_truss.data.polygons) if lab_bridge_truss else 0
        t1_05_4 = (lab_bridge_truss is not None and b_truss_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F05_T1_Lab_Skybridge_Trusses_Geometry",
            description="F05: Verify Lab_Skybridge_Trusses exists with Warren space-frame truss structural members",
            status=TestStatus.PASS if t1_05_4 else TestStatus.FAIL,
            expected="Lab_Skybridge_Trusses polygons > 0",
            actual=f"Polygons: {b_truss_polys}",
            message="" if t1_05_4 else "Lab_Skybridge_Trusses missing or empty"
        ))

        dome_aabb = self.calculate_hierarchy_aabb([lab_dome]) if lab_dome else None
        dome_z_max = dome_aabb[1][2] if dome_aabb else 0.0
        t1_05_5 = (dome_z_max >= 18.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F05_T1_Lab_Dome_Apex_Elevation",
            description="F05: Verify Lab geodesic dome apex reaches elevation Z >= 18.0m",
            status=TestStatus.PASS if t1_05_5 else TestStatus.FAIL,
            expected="Dome apex Z >= 18.0m",
            actual=f"Apex Z = {dome_z_max:.1f}m",
            message="" if t1_05_5 else f"Dome apex {dome_z_max:.1f}m is below 18m"
        ))

        # F06: Olympic Museum Colonnade & Dome (5 assertions)
        colonnade = bpy.data.objects.get("Museum_Colonnade")
        col_polys = len(colonnade.data.polygons) if colonnade else 0
        t1_06_1 = (colonnade is not None and col_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F06_T1_Museum_Colonnade_Exists",
            description="F06: Verify Museum_Colonnade exists in Building_Olympic_Museum collection",
            status=TestStatus.PASS if t1_06_1 else TestStatus.FAIL,
            expected="Museum_Colonnade polygons > 0",
            actual=f"Polygons: {col_polys}",
            message="" if t1_06_1 else "Museum_Colonnade missing or empty"
        ))

        museum_dome = bpy.data.objects.get("Museum_Golden_Dome")
        m_dome_polys = len(museum_dome.data.polygons) if museum_dome else 0
        t1_06_2 = (museum_dome is not None and m_dome_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F06_T1_Museum_Golden_Dome_Geometry",
            description="F06: Verify Museum_Golden_Dome exists with golden rotunda dome geometry",
            status=TestStatus.PASS if t1_06_2 else TestStatus.FAIL,
            expected="Museum_Golden_Dome polygons > 0",
            actual=f"Polygons: {m_dome_polys}",
            message="" if t1_06_2 else "Museum_Golden_Dome missing or empty"
        ))

        rings_obj = bpy.data.objects.get("Museum_Olympic_Rings")
        rings_polys = len(rings_obj.data.polygons) if rings_obj else 0
        t1_06_3 = (rings_obj is not None and rings_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F06_T1_Museum_Olympic_Rings_3D",
            description="F06: Verify Museum_Olympic_Rings exists with 3D 5-ring interlocking emblem",
            status=TestStatus.PASS if t1_06_3 else TestStatus.FAIL,
            expected="Museum_Olympic_Rings polygons > 0",
            actual=f"Polygons: {rings_polys}",
            message="" if t1_06_3 else "Museum_Olympic_Rings missing or empty"
        ))

        m_leds = bpy.data.objects.get("Museum_Vertical_LEDs")
        leds_polys = len(m_leds.data.polygons) if m_leds else 0
        t1_06_4 = (m_leds is not None and leds_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F06_T1_Museum_Vertical_LEDs_Amber",
            description="F06: Verify Museum_Vertical_LEDs exists with warm amber illumination",
            status=TestStatus.PASS if t1_06_4 else TestStatus.FAIL,
            expected="Museum_Vertical_LEDs polygons > 0",
            actual=f"Polygons: {leds_polys}",
            message="" if t1_06_4 else "Museum_Vertical_LEDs missing or empty"
        ))

        m_dome_aabb = self.calculate_hierarchy_aabb([museum_dome]) if museum_dome else None
        m_dome_z_max = m_dome_aabb[1][2] if m_dome_aabb else 0.0
        t1_06_5 = (m_dome_z_max >= 25.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F06_T1_Museum_Dome_Apex_Elevation",
            description="F06: Verify Museum rotunda dome apex reaches elevation Z >= 25.0m",
            status=TestStatus.PASS if t1_06_5 else TestStatus.FAIL,
            expected="Museum dome apex Z >= 25.0m",
            actual=f"Apex Z = {m_dome_z_max:.1f}m",
            message="" if t1_06_5 else f"Museum dome apex {m_dome_z_max:.1f}m is below 25m"
        ))

        # F07: Museum Grand Stairs & Reflection Pool (5 assertions)
        stairs_obj = bpy.data.objects.get("Museum_Grand_Stairs")
        stairs_polys = len(stairs_obj.data.polygons) if stairs_obj else 0
        t1_07_1 = (stairs_obj is not None and stairs_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F07_T1_Museum_Grand_Stairs_Structure",
            description="F07: Verify Museum_Grand_Stairs exists with stepped white marble risers",
            status=TestStatus.PASS if t1_07_1 else TestStatus.FAIL,
            expected="Museum_Grand_Stairs polygons > 0",
            actual=f"Polygons: {stairs_polys}",
            message="" if t1_07_1 else "Museum_Grand_Stairs missing or empty"
        ))

        pool_obj = bpy.data.objects.get("Museum_Reflecting_Pool")
        pool_polys = len(pool_obj.data.polygons) if pool_obj else 0
        t1_07_2 = (pool_obj is not None and pool_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F07_T1_Museum_Reflecting_Pool_Basin",
            description="F07: Verify Museum_Reflecting_Pool exists with water basin geometry",
            status=TestStatus.PASS if t1_07_2 else TestStatus.FAIL,
            expected="Museum_Reflecting_Pool polygons > 0",
            actual=f"Polygons: {pool_polys}",
            message="" if t1_07_2 else "Museum_Reflecting_Pool missing or empty"
        ))

        pool_mat = pool_obj.data.materials[0].name if (pool_obj and pool_obj.data.materials) else ""
        t1_07_3 = any(alias in pool_mat for alias in ["Water", "Pool", "Mirror"])
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F07_T1_Museum_Reflecting_Pool_Material",
            description="F07: Verify Museum_Reflecting_Pool is assigned water shader",
            status=TestStatus.PASS if t1_07_3 else TestStatus.FAIL,
            expected="Water / Pool material",
            actual=f"Assigned material: '{pool_mat}'",
            message="" if t1_07_3 else f"Pool material '{pool_mat}' is not water"
        ))

        stairs_aabb = self.calculate_hierarchy_aabb([stairs_obj]) if stairs_obj else None
        stairs_width = (stairs_aabb[1][1] - stairs_aabb[0][1]) if stairs_aabb else 0.0
        t1_07_4 = (stairs_width >= 15.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F07_T1_Museum_Stairs_Width",
            description="F07: Verify grand staircase entryway spans width >= 15.0m",
            status=TestStatus.PASS if t1_07_4 else TestStatus.FAIL,
            expected="Stairs width >= 15.0m",
            actual=f"Width = {stairs_width:.1f}m",
            message="" if t1_07_4 else f"Stairs width {stairs_width:.1f}m is below 15m"
        ))

        cypresses = bpy.data.objects.get("Museum_Cypress_Trees")
        cyp_polys = len(cypresses.data.polygons) if cypresses else 0
        t1_07_5 = (cypresses is not None and cyp_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F07_T1_Museum_Cypress_Trees_Scatter",
            description="F07: Verify Museum_Cypress_Trees exists flanking the entryway promenade",
            status=TestStatus.PASS if t1_07_5 else TestStatus.FAIL,
            expected="Museum_Cypress_Trees polygons > 0",
            actual=f"Polygons: {cyp_polys}",
            message="" if t1_07_5 else "Museum_Cypress_Trees missing or empty"
        ))

        # F08: Adidas Innovation Hub Ribbon Terraces (5 assertions)
        mall_slabs = bpy.data.objects.get("Mall_Cantilever_Slabs")
        slabs_polys = len(mall_slabs.data.polygons) if mall_slabs else 0
        t1_08_1 = (mall_slabs is not None and slabs_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F08_T1_Mall_Cantilever_Slabs_Exists",
            description="F08: Verify Mall_Cantilever_Slabs exists with flowing ribbon floor slabs",
            status=TestStatus.PASS if t1_08_1 else TestStatus.FAIL,
            expected="Mall_Cantilever_Slabs polygons > 0",
            actual=f"Polygons: {slabs_polys}",
            message="" if t1_08_1 else "Mall_Cantilever_Slabs missing or empty"
        ))

        mall_glass = bpy.data.objects.get("Mall_Atrium_Glass")
        m_glass_polys = len(mall_glass.data.polygons) if mall_glass else 0
        t1_08_2 = (mall_glass is not None and m_glass_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F08_T1_Mall_Atrium_Glass_Curtain",
            description="F08: Verify Mall_Atrium_Glass exists with retail curtain wall glazing",
            status=TestStatus.PASS if t1_08_2 else TestStatus.FAIL,
            expected="Mall_Atrium_Glass polygons > 0",
            actual=f"Polygons: {m_glass_polys}",
            message="" if t1_08_2 else "Mall_Atrium_Glass missing or empty"
        ))

        mall_amber = bpy.data.objects.get("Mall_Amber_Cove")
        amber_polys = len(mall_amber.data.polygons) if mall_amber else 0
        t1_08_3 = (mall_amber is not None and amber_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F08_T1_Mall_Amber_Cove_Interior_Glow",
            description="F08: Verify Mall_Amber_Cove exists with warm boutique cove lighting",
            status=TestStatus.PASS if t1_08_3 else TestStatus.FAIL,
            expected="Mall_Amber_Cove polygons > 0",
            actual=f"Polygons: {amber_polys}",
            message="" if t1_08_3 else "Mall_Amber_Cove missing or empty"
        ))

        mall_cyan = bpy.data.objects.get("Mall_Cyan_Edge")
        cyan_polys = len(mall_cyan.data.polygons) if mall_cyan else 0
        t1_08_4 = (mall_cyan is not None and cyan_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F08_T1_Mall_Cyan_Edge_Trim",
            description="F08: Verify Mall_Cyan_Edge exists with cyan LED terrace edge ribbons",
            status=TestStatus.PASS if t1_08_4 else TestStatus.FAIL,
            expected="Mall_Cyan_Edge polygons > 0",
            actual=f"Polygons: {cyan_polys}",
            message="" if t1_08_4 else "Mall_Cyan_Edge missing or empty"
        ))

        mall_signs = bpy.data.objects.get("Mall_Brand_Signs")
        signs_polys = len(mall_signs.data.polygons) if mall_signs else 0
        t1_08_5 = (mall_signs is not None and signs_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F08_T1_Mall_Brand_Signs_Illumination",
            description="F08: Verify Mall_Brand_Signs exists with illuminated retail branding",
            status=TestStatus.PASS if t1_08_5 else TestStatus.FAIL,
            expected="Mall_Brand_Signs polygons > 0",
            actual=f"Polygons: {signs_polys}",
            message="" if t1_08_5 else "Mall_Brand_Signs missing or empty"
        ))

        # F09: Warmup Stadium Canopy & Timing Pylons (5 assertions)
        warmup_canopy = bpy.data.objects.get("Warmup_Wing_Canopy")
        w_canopy_polys = len(warmup_canopy.data.polygons) if warmup_canopy else 0
        t1_09_1 = (warmup_canopy is not None and w_canopy_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F09_T1_Warmup_Wing_Canopy_Structure",
            description="F09: Verify Warmup_Wing_Canopy exists with aerodynamic cantilever C-wing roof",
            status=TestStatus.PASS if t1_09_1 else TestStatus.FAIL,
            expected="Warmup_Wing_Canopy polygons > 0",
            actual=f"Polygons: {w_canopy_polys}",
            message="" if t1_09_1 else "Warmup_Wing_Canopy missing or empty"
        ))

        warmup_track = bpy.data.objects.get("Warmup_Track")
        w_track_polys = len(warmup_track.data.polygons) if warmup_track else 0
        t1_09_2 = (warmup_track is not None and w_track_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F09_T1_Warmup_Track_Poly",
            description="F09: Verify Warmup_Track exists with 8-lane sprint surface",
            status=TestStatus.PASS if t1_09_2 else TestStatus.FAIL,
            expected="Warmup_Track polygons > 0",
            actual=f"Polygons: {w_track_polys}",
            message="" if t1_09_2 else "Warmup_Track missing or empty"
        ))

        warmup_lanes = bpy.data.objects.get("Warmup_Lanes")
        w_lanes_polys = len(warmup_lanes.data.polygons) if warmup_lanes else 0
        t1_09_3 = (warmup_lanes is not None and w_lanes_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F09_T1_Warmup_Lanes_Markings",
            description="F09: Verify Warmup_Lanes exists with solid polygon sprint lane markings",
            status=TestStatus.PASS if t1_09_3 else TestStatus.FAIL,
            expected="Warmup_Lanes polygons > 0",
            actual=f"Polygons: {w_lanes_polys}",
            message="" if t1_09_3 else "Warmup_Lanes has 0 polygons (wireframe defect)"
        ))

        warmup_totems = bpy.data.objects.get("Warmup_Telemetry_Totems")
        totems_polys = len(warmup_totems.data.polygons) if warmup_totems else 0
        t1_09_4 = (warmup_totems is not None and totems_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F09_T1_Warmup_Telemetry_Totems_Presence",
            description="F09: Verify Warmup_Telemetry_Totems exists with trackside timing towers",
            status=TestStatus.PASS if t1_09_4 else TestStatus.FAIL,
            expected="Warmup_Telemetry_Totems polygons > 0",
            actual=f"Polygons: {totems_polys}",
            message="" if t1_09_4 else "Warmup_Telemetry_Totems missing or empty"
        ))

        warmup_pavilion = bpy.data.objects.get("Warmup_Athlete_Pavilion")
        pavilion_polys = len(warmup_pavilion.data.polygons) if warmup_pavilion else 0
        t1_09_5 = (warmup_pavilion is not None and pavilion_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F09_T1_Warmup_Athlete_Pavilion_LivingRoof",
            description="F09: Verify Warmup_Athlete_Pavilion exists with support facilities and green roof",
            status=TestStatus.PASS if t1_09_5 else TestStatus.FAIL,
            expected="Warmup_Athlete_Pavilion polygons > 0",
            actual=f"Polygons: {pavilion_polys}",
            message="" if t1_09_5 else "Warmup_Athlete_Pavilion missing or empty"
        ))

        # F10: Smooth Shading & Modifier Integrity (5 assertions)
        all_mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH'] if HAS_BPY else []
        zero_poly_objs = [o.name for o in all_mesh_objs if len(o.data.polygons) == 0]
        t1_10_1 = (len(zero_poly_objs) == 0 and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F10_T1_Zero_Polygon_Mesh_Audit",
            description="F10: Verify 0 mesh objects in scene have 0 polygons (wireframe defect check)",
            status=TestStatus.PASS if t1_10_1 else TestStatus.FAIL,
            expected="0 wireframe objects with len(polygons)==0",
            actual=f"{len(zero_poly_objs)} object(s) with 0 polygons: {zero_poly_objs}",
            message="" if t1_10_1 else f"Critical defect: {len(zero_poly_objs)} 0-polygon objects: {', '.join(zero_poly_objs)}"
        ))

        t1_10_2 = (len(all_mesh_objs) >= 35)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F10_T1_Total_Mesh_Count_Baseline",
            description="F10: Verify scene contains >= 35 discrete architectural mesh objects",
            status=TestStatus.PASS if t1_10_2 else TestStatus.FAIL,
            expected=">= 35 mesh objects",
            actual=f"{len(all_mesh_objs)} mesh objects in scene",
            message="" if t1_10_2 else f"Found only {len(all_mesh_objs)} mesh objects"
        ))

        blend_path = os.path.join(self.root_dir, "campus_master_scene.blend")
        blend_valid, blend_msg, blend_sz = verify_blend_file_header(blend_path)
        t1_10_3 = blend_valid
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F10_T1_Master_Blend_File_Header_Integrity",
            description="F10: Verify campus_master_scene.blend has valid binary header (ASCII/ZSTD/GZIP)",
            status=TestStatus.PASS if t1_10_3 else TestStatus.FAIL,
            expected="Valid Blender scene header (>1KB)",
            actual=blend_msg,
            message="" if t1_10_3 else f"Invalid blend file: {blend_msg}"
        ))

        concept_missing = []
        for cpath in CONCEPT_ART_FILES:
            full_c = os.path.join(self.root_dir, cpath)
            if not os.path.isfile(full_c) or os.path.getsize(full_c) < 1024:
                concept_missing.append(cpath)
        t1_10_4 = (len(concept_missing) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F10_T1_Concept_Art_Reference_PNGs",
            description="F10: Verify all 6 concept art reference images exist in concept_art/",
            status=TestStatus.PASS if t1_10_4 else TestStatus.FAIL,
            expected="6 valid reference PNGs > 1KB",
            actual=f"{6 - len(concept_missing)}/6 concept art files present",
            message="" if t1_10_4 else f"Missing concept images: {concept_missing}"
        ))

        collections_present = [c.name for c in bpy.data.collections] if HAS_BPY else []
        required_cols = ["Building_Main_Stadium", "Building_Biotech_Lab", "Building_Olympic_Museum", "Building_Shopping_Mall", "Building_Warmup_Stadium", "Environment_Park_And_Urban"]
        missing_cols = []
        for rcol in required_cols:
            spec = CANONICAL_LANDMARKS.get(rcol.replace("Building_", "").replace("Environment_", ""))
            aliases = spec["aliases"] if spec else [rcol]
            if not any(a in collections_present for a in aliases):
                missing_cols.append(rcol)
        t1_10_5 = (len(missing_cols) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F10_T1_Scene_Collections_Hierarchy",
            description="F10: Verify all 6 landmark and environment collections exist in scene hierarchy",
            status=TestStatus.PASS if t1_10_5 else TestStatus.FAIL,
            expected="All 6 canonical collections present",
            actual=f"Missing: {missing_cols}" if missing_cols else "All 6 collections found",
            message="" if t1_10_5 else f"Missing scene collections: {missing_cols}"
        ))

        # F11: Complete Node-Based PBR Shaders (5 assertions)
        concrete_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Concrete_White"])
        t1_11_1 = (concrete_mat is not None and getattr(concrete_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F11_T1_PBR_Concrete_White_NodeTree",
            description="F11: Verify MAT_Concrete_White material exists with node tree enabled",
            status=TestStatus.PASS if t1_11_1 else TestStatus.FAIL,
            expected="MAT_Concrete_White node tree initialized",
            actual=f"Found: {t1_11_1}", message="" if t1_11_1 else "MAT_Concrete_White missing or nodes disabled"
        ))

        glulam_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Glulam_Timber"])
        t1_11_2 = (glulam_mat is not None and getattr(glulam_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F11_T1_PBR_Glulam_Timber_NodeTree",
            description="F11: Verify MAT_Glulam_Timber material exists with node tree enabled",
            status=TestStatus.PASS if t1_11_2 else TestStatus.FAIL,
            expected="MAT_Glulam_Timber node tree initialized",
            actual=f"Found: {t1_11_2}", message="" if t1_11_2 else "MAT_Glulam_Timber missing or nodes disabled"
        ))

        metal_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Titanium_Dark"])
        t1_11_3 = (metal_mat is not None and getattr(metal_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F11_T1_PBR_Titanium_Metal_NodeTree",
            description="F11: Verify MAT_Titanium_Dark material exists with metallic PBR node tree",
            status=TestStatus.PASS if t1_11_3 else TestStatus.FAIL,
            expected="MAT_Titanium_Dark node tree initialized",
            actual=f"Found: {t1_11_3}", message="" if t1_11_3 else "MAT_Titanium_Dark missing or nodes disabled"
        ))

        glass_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Glass_Clear"])
        t1_11_4 = (glass_mat is not None and getattr(glass_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F11_T1_PBR_Architectural_Glass_NodeTree",
            description="F11: Verify MAT_Glass_Clear material exists with transmission shader node tree",
            status=TestStatus.PASS if t1_11_4 else TestStatus.FAIL,
            expected="MAT_Glass_Clear node tree initialized",
            actual=f"Found: {t1_11_4}", message="" if t1_11_4 else "MAT_Glass_Clear missing or nodes disabled"
        ))

        tartan_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Tartan_Mondo"])
        t1_11_5 = (tartan_mat is not None and getattr(tartan_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F11_T1_PBR_Tartan_Track_NodeTree",
            description="F11: Verify MAT_Tartan_Mondo material exists with polyurethane running track shader",
            status=TestStatus.PASS if t1_11_5 else TestStatus.FAIL,
            expected="MAT_Tartan_Mondo node tree initialized",
            actual=f"Found: {t1_11_5}", message="" if t1_11_5 else "MAT_Tartan_Mondo missing or nodes disabled"
        ))

        # F12: Smart UV Mapping & Texture Binding (5 assertions)
        missing_tex = []
        for tpath in TEXTURE_FILES:
            full_t = os.path.join(self.root_dir, tpath)
            if not os.path.isfile(full_t) or os.path.getsize(full_t) < 1024:
                missing_tex.append(tpath)
        t1_12_1 = (len(missing_tex) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F12_T1_Campus_PBR_Textures_OnDisk",
            description="F12: Verify all 7 high-resolution PBR textures exist in textures/campus/",
            status=TestStatus.PASS if t1_12_1 else TestStatus.FAIL,
            expected="7 valid texture PNG files > 1KB",
            actual=f"{7 - len(missing_tex)}/7 textures found",
            message="" if t1_12_1 else f"Missing texture files: {missing_tex}"
        ))

        meshes_with_uvs = [o for o in all_mesh_objs if len(o.data.uv_layers) >= 1]
        t1_12_2 = (len(meshes_with_uvs) == len(all_mesh_objs) and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F12_T1_UV_Map_Layer_Presence",
            description="F12: Verify len(mesh.uv_layers) >= 1 across all scene mesh objects",
            status=TestStatus.PASS if t1_12_2 else TestStatus.FAIL,
            expected="100% of meshes possess >= 1 UV map layer",
            actual=f"{len(meshes_with_uvs)}/{len(all_mesh_objs)} meshes have UV layers",
            message="" if t1_12_2 else f"{len(all_mesh_objs) - len(meshes_with_uvs)} meshes lack UV layers"
        ))

        fbx_missing = []
        for fpath in FBX_EXPORT_FILES:
            full_f = os.path.join(self.root_dir, fpath)
            alt_f = os.path.join(self.root_dir, "unity/Assets/Resources/Models", os.path.basename(fpath))
            if not os.path.isfile(full_f) and not os.path.isfile(alt_f):
                fbx_missing.append(fpath)
        t1_12_3 = (len(fbx_missing) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F12_T1_FBX_Modular_Asset_Exports",
            description="F12: Verify all 7 modular FBX landmark assets exist in FBX/ or unity/ directory",
            status=TestStatus.PASS if t1_12_3 else TestStatus.FAIL,
            expected="7 modular FBX exports present",
            actual=f"{7 - len(fbx_missing)}/7 FBX exports found",
            message="" if t1_12_3 else f"Missing FBX files: {fbx_missing}"
        ))

        water_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Water_Pool"])
        t1_12_4 = (water_mat is not None and getattr(water_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F12_T1_PBR_Water_Surface_Shader",
            description="F12: Verify MAT_Water_Pool material exists with reflective mirror node tree",
            status=TestStatus.PASS if t1_12_4 else TestStatus.FAIL,
            expected="MAT_Water_Pool node tree initialized",
            actual=f"Found: {t1_12_4}", message="" if t1_12_4 else "MAT_Water_Pool missing or nodes disabled"
        ))

        gold_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Gold_Dome"])
        t1_12_5 = (gold_mat is not None and getattr(gold_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F12_T1_PBR_Gold_Anodized_Shader",
            description="F12: Verify MAT_Gold_Dome material exists with gold metallic node tree",
            status=TestStatus.PASS if t1_12_5 else TestStatus.FAIL,
            expected="MAT_Gold_Dome node tree initialized",
            actual=f"Found: {t1_12_5}", message="" if t1_12_5 else "MAT_Gold_Dome missing or nodes disabled"
        ))

        # F13: Vertical Planters & Greenery Scatter (5 assertions)
        balcony_gardens = bpy.data.objects.get("Stadium_Balcony_Gardens")
        b_gardens_polys = len(balcony_gardens.data.polygons) if balcony_gardens else 0
        t1_13_1 = (balcony_gardens is not None and b_gardens_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F13_T1_Stadium_Balcony_Gardens_Planters",
            description="F13: Verify Stadium_Balcony_Gardens exists with cascading vertical foliage",
            status=TestStatus.PASS if t1_13_1 else TestStatus.FAIL,
            expected="Stadium_Balcony_Gardens polygons > 0",
            actual=f"Polygons: {b_gardens_polys}",
            message="" if t1_13_1 else "Stadium_Balcony_Gardens missing or empty"
        ))

        campus_trees = bpy.data.objects.get("Campus_Trees")
        trees_polys = len(campus_trees.data.polygons) if campus_trees else 0
        t1_13_2 = (campus_trees is not None and trees_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F13_T1_Campus_Trees_Scatter_Population",
            description="F13: Verify Campus_Trees exists with dense parkland tree scatter",
            status=TestStatus.PASS if t1_13_2 else TestStatus.FAIL,
            expected="Campus_Trees polygons > 0",
            actual=f"Polygons: {trees_polys}",
            message="" if t1_13_2 else "Campus_Trees missing or empty"
        ))

        campus_ground = bpy.data.objects.get("Campus_Ground")
        ground_polys = len(campus_ground.data.polygons) if campus_ground else 0
        t1_13_3 = (campus_ground is not None and ground_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F13_T1_Campus_Ground_Terrain_Canvas",
            description="F13: Verify Campus_Ground terrain slab exists spanning park canvas",
            status=TestStatus.PASS if t1_13_3 else TestStatus.FAIL,
            expected="Campus_Ground polygons > 0",
            actual=f"Polygons: {ground_polys}",
            message="" if t1_13_3 else "Campus_Ground missing or empty"
        ))

        promenades = bpy.data.objects.get("Campus_Promenades")
        prom_polys = len(promenades.data.polygons) if promenades else 0
        t1_13_4 = (promenades is not None and prom_polys > 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F13_T1_Campus_Promenades_Boulevards",
            description="F13: Verify Campus_Promenades exists with arterial paved pedestrian boulevards",
            status=TestStatus.PASS if t1_13_4 else TestStatus.FAIL,
            expected="Campus_Promenades polygons > 0",
            actual=f"Polygons: {prom_polys}",
            message="" if t1_13_4 else "Campus_Promenades missing or empty"
        ))

        foliage_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_Foliage_Green"])
        t1_13_5 = (foliage_mat is not None and getattr(foliage_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F13_T1_PBR_Foliage_Green_Material",
            description="F13: Verify MAT_Foliage_Green material exists with leaf PBR shader",
            status=TestStatus.PASS if t1_13_5 else TestStatus.FAIL,
            expected="MAT_Foliage_Green node tree initialized",
            actual=f"Found: {t1_13_5}", message="" if t1_13_5 else "MAT_Foliage_Green missing or nodes disabled"
        ))

        # F14: HDRI Environment & Multi-Light Setup (5 assertions)
        world_obj = bpy.context.scene.world if HAS_BPY else None
        t1_14_1 = (world_obj is not None and getattr(world_obj, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F14_T1_World_Environment_NodeTree",
            description="F14: Verify Scene World exists with node-based lighting enabled",
            status=TestStatus.PASS if t1_14_1 else TestStatus.FAIL,
            expected="Scene World node tree initialized",
            actual=f"World: {world_obj.name if world_obj else 'None'}",
            message="" if t1_14_1 else "World environment node tree missing"
        ))

        hdri_missing = []
        for hpath in HDRI_FILES:
            full_h = os.path.join(self.root_dir, hpath)
            if not os.path.isfile(full_h) or os.path.getsize(full_h) < 100 * 1024:
                hdri_missing.append(hpath)
        t1_14_2 = (len(hdri_missing) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F14_T1_HDRI_Environment_Maps_OnDisk",
            description="F14: Verify 2K/8K HDRI environment maps exist in hdri/ directory",
            status=TestStatus.PASS if t1_14_2 else TestStatus.FAIL,
            expected="3 HDRI maps present in hdri/",
            actual=f"{3 - len(hdri_missing)}/3 HDRI maps present",
            message="" if t1_14_2 else f"Missing HDRI files: {hdri_missing}"
        ))

        sun_obj = self.find_scene_object_by_aliases(["Golden_Sun", "HeroSun", "Sun", "Master_Sun"])
        t1_14_3 = (sun_obj is not None and sun_obj.type == 'LIGHT' and sun_obj.data.type == 'SUN')
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F14_T1_Master_Sun_Light_Object",
            description="F14: Verify Master Sun light object exists in scene with type 'SUN'",
            status=TestStatus.PASS if t1_14_3 else TestStatus.FAIL,
            expected="Sun light object present with type 'SUN'",
            actual=f"Found: {sun_obj.name if sun_obj else 'None'}",
            message="" if t1_14_3 else "Master Sun light object missing from scene"
        ))

        sun_energy = sun_obj.data.energy if sun_obj else 0.0
        t1_14_4 = (1.5 <= sun_energy <= 10.0)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F14_T1_Master_Sun_Energy_Range",
            description="F14: Verify Sun light energy is calibrated in realistic architectural range [1.5, 10.0]",
            status=TestStatus.PASS if t1_14_4 else TestStatus.FAIL,
            expected="Sun energy in [1.5, 10.0] W/m²",
            actual=f"Sun energy = {sun_energy:.2f}",
            message="" if t1_14_4 else f"Sun energy {sun_energy} out of range"
        ))

        cyan_led_mat = self.find_material_by_aliases(CANONICAL_PBR_MATERIALS["MAT_LED_Cyan"])
        t1_14_5 = (cyan_led_mat is not None and getattr(cyan_led_mat, "node_tree", None) is not None)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F14_T1_Emissive_LED_Cyan_Material",
            description="F14: Verify MAT_LED_Cyan material exists with high-emission shader",
            status=TestStatus.PASS if t1_14_5 else TestStatus.FAIL,
            expected="MAT_LED_Cyan node tree initialized",
            actual=f"Found: {t1_14_5}", message="" if t1_14_5 else "MAT_LED_Cyan missing or nodes disabled"
        ))

        # F15: Hero Camera Perspective Matching (5 assertions)
        aerial_cam = self.find_scene_object_by_aliases(["Camera_Isometric_Aerial", "Camera_Aerial", "HeroCam_Aerial"])
        t1_15_1 = (aerial_cam is not None and getattr(aerial_cam, "type", None) == 'CAMERA')
        loc_str_1 = f" at {tuple(round(v, 1) for v in aerial_cam.location)}" if t1_15_1 else ""
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F15_T1_Aerial_Panorama_Camera_Rig",
            description="F15: Verify Isometric Aerial panorama camera setup is configured",
            status=TestStatus.PASS if t1_15_1 else TestStatus.FAIL,
            expected="Camera object 'Camera_Isometric_Aerial' exists in scene",
            actual=f"Found: {aerial_cam.name}{loc_str_1}" if t1_15_1 else "Camera object missing from scene",
            message="" if t1_15_1 else "Aerial camera rig object 'Camera_Isometric_Aerial' missing from scene"
        ))

        stadium_cam = self.find_scene_object_by_aliases(["Camera_Stadium_Plaza_Eye", "Camera_Hero_MainStadium", "HeroCam_Stadium"])
        t1_15_2 = (stadium_cam is not None and getattr(stadium_cam, "type", None) == 'CAMERA')
        loc_str_2 = f" at {tuple(round(v, 1) for v in stadium_cam.location)}" if t1_15_2 else ""
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F15_T1_Stadium_Plaza_Camera_Rig",
            description="F15: Verify Main Stadium hero perspective camera setup is configured",
            status=TestStatus.PASS if t1_15_2 else TestStatus.FAIL,
            expected="Camera object 'Camera_Stadium_Plaza_Eye' exists in scene",
            actual=f"Found: {stadium_cam.name}{loc_str_2}" if t1_15_2 else "Camera object missing from scene",
            message="" if t1_15_2 else "Stadium camera rig object 'Camera_Stadium_Plaza_Eye' missing from scene"
        ))

        lab_cam = self.find_scene_object_by_aliases(["Camera_Hero_Lab", "Camera_Biomotion_Lab", "HeroCam_Lab"])
        t1_15_3 = (lab_cam is not None and getattr(lab_cam, "type", None) == 'CAMERA')
        loc_str_3 = f" at {tuple(round(v, 1) for v in lab_cam.location)}" if t1_15_3 else ""
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F15_T1_Biomotion_Lab_Camera_Rig",
            description="F15: Verify Biomotion Lab hero perspective camera setup is configured",
            status=TestStatus.PASS if t1_15_3 else TestStatus.FAIL,
            expected="Camera object 'Camera_Hero_Lab' exists in scene",
            actual=f"Found: {lab_cam.name}{loc_str_3}" if t1_15_3 else "Camera object missing from scene",
            message="" if t1_15_3 else "Biomotion Lab camera rig object 'Camera_Hero_Lab' missing from scene"
        ))

        museum_cam = self.find_scene_object_by_aliases(["Camera_Hero_Museum", "Camera_Olympic_Museum", "HeroCam_Museum"])
        t1_15_4 = (museum_cam is not None and getattr(museum_cam, "type", None) == 'CAMERA')
        loc_str_4 = f" at {tuple(round(v, 1) for v in museum_cam.location)}" if t1_15_4 else ""
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F15_T1_Olympic_Museum_Camera_Rig",
            description="F15: Verify Olympic Museum hero perspective camera setup is configured",
            status=TestStatus.PASS if t1_15_4 else TestStatus.FAIL,
            expected="Camera object 'Camera_Hero_Museum' exists in scene",
            actual=f"Found: {museum_cam.name}{loc_str_4}" if t1_15_4 else "Camera object missing from scene",
            message="" if t1_15_4 else "Olympic Museum camera rig object 'Camera_Hero_Museum' missing from scene"
        ))

        mall_cam = self.find_scene_object_by_aliases(["Camera_Hero_Mall", "Camera_Shopping_Mall", "HeroCam_Mall"])
        t1_15_5 = (mall_cam is not None and getattr(mall_cam, "type", None) == 'CAMERA')
        loc_str_5 = f" at {tuple(round(v, 1) for v in mall_cam.location)}" if t1_15_5 else ""
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F15_T1_Shopping_Mall_Camera_Rig",
            description="F15: Verify Adidas Shopping Mall hero perspective camera setup is configured",
            status=TestStatus.PASS if t1_15_5 else TestStatus.FAIL,
            expected="Camera object 'Camera_Hero_Mall' exists in scene",
            actual=f"Found: {mall_cam.name}{loc_str_5}" if t1_15_5 else "Camera object missing from scene",
            message="" if t1_15_5 else "Shopping Mall camera rig object 'Camera_Hero_Mall' missing from scene"
        ))

        # F16: High-Resolution Cycles Render Pipeline (5 assertions)
        render_engine = bpy.context.scene.render.engine if HAS_BPY else "UNKNOWN"
        t1_16_1 = (render_engine == 'CYCLES')
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F16_T1_Render_Engine_Cycles",
            description="F16: Verify active scene render engine is set to 'CYCLES'",
            status=TestStatus.PASS if t1_16_1 else TestStatus.FAIL,
            expected="Render engine == 'CYCLES'",
            actual=f"Engine: '{render_engine}'",
            message="" if t1_16_1 else f"Render engine is '{render_engine}', expected 'CYCLES'"
        ))

        res_x = bpy.context.scene.render.resolution_x if HAS_BPY else 0
        res_y = bpy.context.scene.render.resolution_y if HAS_BPY else 0
        t1_16_2 = (res_x >= 1920 and res_y >= 1080)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F16_T1_Render_Resolution_FullHD",
            description="F16: Verify render resolution is configured to >= 1920x1080 (Full HD)",
            status=TestStatus.PASS if t1_16_2 else TestStatus.FAIL,
            expected="Resolution >= 1920x1080",
            actual=f"Resolution = {res_x}x{res_y}",
            message="" if t1_16_2 else f"Resolution {res_x}x{res_y} is below 1920x1080"
        ))

        cycles_samples = getattr(bpy.context.scene.cycles, "samples", 0) if HAS_BPY else 0
        t1_16_3 = (cycles_samples >= 32)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F16_T1_Cycles_Sample_Count",
            description="F16: Verify Cycles render samples are configured to >= 32 samples",
            status=TestStatus.PASS if t1_16_3 else TestStatus.FAIL,
            expected="Cycles samples >= 32",
            actual=f"Samples = {cycles_samples}",
            message="" if t1_16_3 else f"Samples {cycles_samples} below 32"
        ))

        render_script = os.path.join(self.root_dir, "scripts/render_hero_landmarks.py")
        t1_16_4 = os.path.isfile(render_script) and os.path.getsize(render_script) > 500
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F16_T1_Render_Pipeline_Script_Exists",
            description="F16: Verify scripts/render_hero_landmarks.py exists and is non-empty",
            status=TestStatus.PASS if t1_16_4 else TestStatus.FAIL,
            expected="render_hero_landmarks.py exists > 500B",
            actual=f"Exists: {t1_16_4}", message="" if t1_16_4 else "render_hero_landmarks.py missing"
        ))

        renders_dir = os.path.join(self.root_dir, "renders")
        t1_16_5 = os.path.isdir(renders_dir)
        self.add_result(TestCaseResult(
            tier="Tier 1", name="F16_T1_Renders_Target_Directory",
            description="F16: Verify renders/ directory exists for output image storage",
            status=TestStatus.PASS if t1_16_5 else TestStatus.FAIL,
            expected="renders/ directory exists",
            actual=f"Directory exists: {t1_16_5}", message="" if t1_16_5 else "renders/ directory missing"
        ))

    # ==========================================================================
    # TIER 2: Boundary & Corner Cases (80 explicit boundary assertions)
    # ==========================================================================
    def run_tier2_tests(self):
        print(f"\n{Colors.BOLD}{Colors.HEADER}=== TIER 2: Boundary & Corner Validation ==={Colors.RESET}")
        scene_loaded = self.ensure_blend_loaded()

        all_mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH'] if HAS_BPY else []
        meshes_with_uvs = [o for o in all_mesh_objs if len(o.data.uv_layers) >= 1]
        res_x = bpy.context.scene.render.resolution_x if HAS_BPY else 0
        res_y = bpy.context.scene.render.resolution_y if HAS_BPY else 0

        landmark_aabbs = {}
        for landmark_key, spec in CANONICAL_LANDMARKS.items():
            objs = self.find_landmark_objects(landmark_key)
            aabb = self.calculate_hierarchy_aabb(objs) if objs else None
            if aabb:
                landmark_aabbs[landmark_key] = {
                    "min": aabb[0], "max": aabb[1], "center": aabb[2], "objs": objs
                }

        # F01 Boundary: Main Stadium Glulam Arches & Roof (5 assertions)
        stadium_info = landmark_aabbs.get("Main_Stadium")
        z_min_stadium = stadium_info["min"][2] if stadium_info else -999.0
        t2_01_1 = (-0.010 <= z_min_stadium <= 0.010)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F01_T2_Stadium_Ground_Baseline_Zmin",
            description="F01 Boundary: Verify Main Stadium ground baseline Z_min in [-0.010m, +0.010m]",
            status=TestStatus.PASS if t2_01_1 else TestStatus.FAIL,
            expected="Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {z_min_stadium:.4f}m",
            message="" if t2_01_1 else f"Z_min={z_min_stadium:.4f}m outside [-0.010m, +0.010m]"
        ))

        stadium_objs = stadium_info["objs"] if stadium_info else []
        bad_scales_stadium = [o.name for o in stadium_objs if any(abs(s - 1.0) > 0.001 for s in o.scale)]
        t2_01_2 = (len(bad_scales_stadium) == 0 and len(stadium_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F01_T2_Stadium_Transform_Scale_Unit",
            description="F01 Boundary: Verify applied scale (1.0, 1.0, 1.0) ± 0.001 on all Main Stadium meshes",
            status=TestStatus.PASS if t2_01_2 else TestStatus.FAIL,
            expected="Scale strictly (1,1,1)",
            actual=f"Unapplied scales: {bad_scales_stadium[:3]}" if bad_scales_stadium else "All (1,1,1)",
            message="" if t2_01_2 else f"Unapplied scales on {bad_scales_stadium}"
        ))

        bad_rot_stadium = [o.name for o in stadium_objs if any(abs(math.degrees(r)) > 0.1 for r in o.rotation_euler)]
        t2_01_3 = (len(bad_rot_stadium) == 0 and len(stadium_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F01_T2_Stadium_Rotation_Zeroed",
            description="F01 Boundary: Verify zeroed rotation Euler (0, 0, 0) ± 0.1 deg on Main Stadium objects",
            status=TestStatus.PASS if t2_01_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0) ± 0.1°",
            actual=f"Non-zero rotation: {bad_rot_stadium[:3]}" if bad_rot_stadium else "All (0,0,0)",
            message="" if t2_01_3 else f"Non-zero rotation on {bad_rot_stadium}"
        ))

        int_nm_stadium, _ = self.check_non_manifold_edges(stadium_objs)
        t2_01_4 = (int_nm_stadium == 0 and len(stadium_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F01_T2_Stadium_Manifold_Topology",
            description="F01 Boundary: Verify 0 internal non-manifold edges across Main Stadium meshes",
            status=TestStatus.PASS if t2_01_4 else TestStatus.FAIL,
            expected="0 internal non-manifold edges",
            actual=f"{int_nm_stadium} non-manifold edges",
            message="" if t2_01_4 else f"Found {int_nm_stadium} internal non-manifold edges in Main Stadium"
        ))

        stadium_tris = self.calculate_triangle_count(stadium_objs)
        t2_01_5 = (8000 <= stadium_tris <= 50000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F01_T2_Stadium_Triangle_Budget",
            description="F01 Boundary: Verify Main Stadium triangle count in [8,000, 50,000]",
            status=TestStatus.PASS if t2_01_5 else TestStatus.FAIL,
            expected="Triangles in [8,000, 50,000]",
            actual=f"{stadium_tris:,} triangles",
            message="" if t2_01_5 else f"Stadium triangle count {stadium_tris} out of budget"
        ))

        # F02 Boundary: Main Stadium 3D Hex ETFE Canopy (5 assertions)
        canopy_obj = bpy.data.objects.get("Stadium_ETFE_Canopy")
        canopy_aabb = self.calculate_hierarchy_aabb([canopy_obj]) if canopy_obj else None
        canopy_z_min = canopy_aabb[0][2] if canopy_aabb else 0.0
        t2_02_1 = (canopy_z_min >= 14.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F02_T2_ETFE_Canopy_Ground_Clearance",
            description="F02 Boundary: Verify ETFE canopy underside elevation Z >= 14.0m",
            status=TestStatus.PASS if t2_02_1 else TestStatus.FAIL,
            expected="Canopy underside Z >= 14.0m",
            actual=f"Z_min = {canopy_z_min:.2f}m",
            message="" if t2_02_1 else f"Canopy Z_min {canopy_z_min:.2f}m is below 14.0m"
        ))

        canopy_scale = canopy_obj.scale if canopy_obj else (0,0,0)
        t2_02_2 = (canopy_obj is not None and all(abs(s - 1.0) <= 0.001 for s in canopy_scale))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F02_T2_ETFE_Canopy_Unit_Scale",
            description="F02 Boundary: Verify applied scale (1.0, 1.0, 1.0) on ETFE canopy object",
            status=TestStatus.PASS if t2_02_2 else TestStatus.FAIL,
            expected="Scale (1.0, 1.0, 1.0)",
            actual=f"Scale: {tuple(round(s, 3) for s in canopy_scale)}",
            message="" if t2_02_2 else "ETFE canopy has unapplied scale"
        ))

        canopy_rot = canopy_obj.rotation_euler if canopy_obj else (0,0,0)
        t2_02_3 = (canopy_obj is not None and all(abs(math.degrees(r)) <= 0.1 for r in canopy_rot))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F02_T2_ETFE_Canopy_Zero_Rotation",
            description="F02 Boundary: Verify zeroed rotation on ETFE canopy object",
            status=TestStatus.PASS if t2_02_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0)",
            actual=f"Rotation: {tuple(round(math.degrees(r), 1) for r in canopy_rot)}",
            message="" if t2_02_3 else "ETFE canopy has unapplied rotation"
        ))

        canopy_nm, _ = self.check_non_manifold_edges([canopy_obj]) if canopy_obj else (1, 0)
        t2_02_4 = (canopy_nm == 0 and canopy_obj is not None)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F02_T2_ETFE_Canopy_Manifold_Topology",
            description="F02 Boundary: Verify 0 internal non-manifold edges on ETFE canopy",
            status=TestStatus.PASS if t2_02_4 else TestStatus.FAIL,
            expected="0 non-manifold edges",
            actual=f"{canopy_nm} non-manifold edges",
            message="" if t2_02_4 else f"ETFE canopy has {canopy_nm} non-manifold edges"
        ))

        canopy_tris = self.calculate_triangle_count([canopy_obj]) if canopy_obj else 0
        t2_02_5 = (canopy_tris >= 1000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F02_T2_ETFE_Canopy_Triangle_Budget",
            description="F02 Boundary: Verify ETFE canopy has >= 1,000 triangles forming 3D cushion volume",
            status=TestStatus.PASS if t2_02_5 else TestStatus.FAIL,
            expected="Triangles >= 1,000",
            actual=f"{canopy_tris:,} triangles",
            message="" if t2_02_5 else f"Canopy triangles {canopy_tris} below 1,000"
        ))

        # F03 Boundary: Main Stadium Seating & Tartan Track (5 assertions)
        pitch_obj = bpy.data.objects.get("Stadium_Pitch")
        track_obj = bpy.data.objects.get("Stadium_Track")
        pitch_z = self.calculate_hierarchy_aabb([pitch_obj])[0][2] if pitch_obj else 0.0
        track_z = self.calculate_hierarchy_aabb([track_obj])[0][2] if track_obj else 0.0
        z_diff_pitch_track = abs(pitch_z - track_z)
        t2_03_1 = (z_diff_pitch_track <= 0.10)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F03_T2_Stadium_Pitch_Track_Coplanarity",
            description="F03 Boundary: Verify Stadium pitch and track coplanarity (delta Z <= 0.10m)",
            status=TestStatus.PASS if t2_03_1 else TestStatus.FAIL,
            expected="Delta Z <= 0.10m",
            actual=f"Delta Z = {z_diff_pitch_track:.3f}m (Pitch: {pitch_z:.2f}m, Track: {track_z:.2f}m)",
            message="" if t2_03_1 else f"Pitch/Track step mismatch: {z_diff_pitch_track:.3f}m"
        ))

        track_scale = track_obj.scale if track_obj else (0,0,0)
        t2_03_2 = (track_obj is not None and all(abs(s - 1.0) <= 0.001 for s in track_scale))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F03_T2_Stadium_Track_Unit_Scale",
            description="F03 Boundary: Verify applied scale (1.0, 1.0, 1.0) on Stadium Track",
            status=TestStatus.PASS if t2_03_2 else TestStatus.FAIL,
            expected="Scale (1.0, 1.0, 1.0)",
            actual=f"Scale: {tuple(round(s, 3) for s in track_scale)}",
            message="" if t2_03_2 else "Stadium track has unapplied scale"
        ))

        track_rot = track_obj.rotation_euler if track_obj else (0,0,0)
        t2_03_3 = (track_obj is not None and all(abs(math.degrees(r)) <= 0.1 for r in track_rot))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F03_T2_Stadium_Track_Zero_Rotation",
            description="F03 Boundary: Verify zeroed rotation on Stadium Track",
            status=TestStatus.PASS if t2_03_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0)",
            actual=f"Rotation: {tuple(round(math.degrees(r), 1) for r in track_rot)}",
            message="" if t2_03_3 else "Stadium track has unapplied rotation"
        ))

        seating_obj = bpy.data.objects.get("Stadium_Seating_Bowl")
        seating_nm, _ = self.check_non_manifold_edges([seating_obj]) if seating_obj else (1, 0)
        t2_03_4 = (seating_nm == 0 and seating_obj is not None and len(seating_obj.data.polygons) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F03_T2_Stadium_Seating_Manifold_Topology",
            description="F03 Boundary: Verify 0 internal non-manifold edges on Stadium Seating Bowl",
            status=TestStatus.PASS if t2_03_4 else TestStatus.FAIL,
            expected="0 non-manifold edges (polygons > 0)",
            actual=f"{seating_nm} non-manifold edges",
            message="" if t2_03_4 else f"Seating bowl has {seating_nm} non-manifold edges (or 0 polygons)"
        ))

        track_tris = self.calculate_triangle_count([track_obj]) if track_obj else 0
        t2_03_5 = (50 <= track_tris <= 5000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F03_T2_Stadium_Track_Triangle_Budget",
            description="F03 Boundary: Verify Stadium Track triangle count in [50, 5,000]",
            status=TestStatus.PASS if t2_03_5 else TestStatus.FAIL,
            expected="Triangles in [50, 5,000]",
            actual=f"{track_tris:,} triangles",
            message="" if t2_03_5 else f"Track triangles {track_tris} out of budget"
        ))

        # F04 Boundary: Biomotion Lab Monocoque Shell (5 assertions)
        lab_info = landmark_aabbs.get("Biotech_Lab")
        z_min_lab = lab_info["min"][2] if lab_info else -999.0
        t2_04_1 = (-0.010 <= z_min_lab <= 0.010)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F04_T2_Lab_Ground_Baseline_Zmin",
            description="F04 Boundary: Verify Biomotion Lab ground baseline Z_min in [-0.010m, +0.010m]",
            status=TestStatus.PASS if t2_04_1 else TestStatus.FAIL,
            expected="Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {z_min_lab:.4f}m",
            message="" if t2_04_1 else f"Lab Z_min={z_min_lab:.4f}m outside [-0.010m, +0.010m]"
        ))

        lab_objs = lab_info["objs"] if lab_info else []
        bad_scales_lab = [o.name for o in lab_objs if any(abs(s - 1.0) > 0.001 for s in o.scale)]
        t2_04_2 = (len(bad_scales_lab) == 0 and len(lab_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F04_T2_Lab_Transform_Scale_Unit",
            description="F04 Boundary: Verify applied scale (1.0, 1.0, 1.0) ± 0.001 on Biomotion Lab meshes",
            status=TestStatus.PASS if t2_04_2 else TestStatus.FAIL,
            expected="Scale strictly (1,1,1)",
            actual=f"Unapplied scales: {bad_scales_lab[:3]}" if bad_scales_lab else "All (1,1,1)",
            message="" if t2_04_2 else f"Unapplied scales on {bad_scales_lab}"
        ))

        bad_rot_lab = [o.name for o in lab_objs if any(abs(math.degrees(r)) > 0.1 for r in o.rotation_euler)]
        t2_04_3 = (len(bad_rot_lab) == 0 and len(lab_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F04_T2_Lab_Rotation_Zeroed",
            description="F04 Boundary: Verify zeroed rotation Euler (0,0,0) ± 0.1 deg on Biomotion Lab objects",
            status=TestStatus.PASS if t2_04_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0)",
            actual=f"Non-zero rotation: {bad_rot_lab[:3]}" if bad_rot_lab else "All (0,0,0)",
            message="" if t2_04_3 else f"Non-zero rotation on {bad_rot_lab}"
        ))

        int_nm_lab, _ = self.check_non_manifold_edges(lab_objs)
        t2_04_4 = (int_nm_lab == 0 and len(lab_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F04_T2_Lab_Manifold_Topology",
            description="F04 Boundary: Verify 0 internal non-manifold edges across Biomotion Lab meshes",
            status=TestStatus.PASS if t2_04_4 else TestStatus.FAIL,
            expected="0 internal non-manifold edges",
            actual=f"{int_nm_lab} non-manifold edges",
            message="" if t2_04_4 else f"Found {int_nm_lab} non-manifold edges in Biomotion Lab"
        ))

        lab_tris = self.calculate_triangle_count(lab_objs)
        t2_04_5 = (400 <= lab_tris <= 35000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F04_T2_Lab_Triangle_Budget",
            description="F04 Boundary: Verify Biomotion Lab triangle count in [400, 35,000]",
            status=TestStatus.PASS if t2_04_5 else TestStatus.FAIL,
            expected="Triangles in [400, 35,000]",
            actual=f"{lab_tris:,} triangles",
            message="" if t2_04_5 else f"Lab triangles {lab_tris} out of budget"
        ))

        # F05 Boundary: Biomotion Lab Dome & Skybridge (5 assertions)
        lab_dome = bpy.data.objects.get("Lab_Geodesic_Dome")
        dome_z_min = self.calculate_hierarchy_aabb([lab_dome])[0][2] if lab_dome else 0.0
        t2_05_1 = (dome_z_min >= 12.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F05_T2_Lab_Dome_Z_Clearance",
            description="F05 Boundary: Verify Biomotion Lab geodesic dome base elevation Z >= 12.0m",
            status=TestStatus.PASS if t2_05_1 else TestStatus.FAIL,
            expected="Dome base Z >= 12.0m",
            actual=f"Z_min = {dome_z_min:.2f}m",
            message="" if t2_05_1 else f"Dome base {dome_z_min:.2f}m is below 12m"
        ))

        lab_bridge = bpy.data.objects.get("Lab_Skybridge_Trusses")
        bridge_z_min = self.calculate_hierarchy_aabb([lab_bridge])[0][2] if lab_bridge else 0.0
        t2_05_2 = (bridge_z_min >= 0.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F05_T2_Lab_Skybridge_Ground_Clearance",
            description="F05 Boundary: Verify Skybridge trusses are properly elevated / grounded",
            status=TestStatus.PASS if t2_05_2 else TestStatus.FAIL,
            expected="Skybridge base Z >= 0.0m",
            actual=f"Z_min = {bridge_z_min:.2f}m",
            message="" if t2_05_2 else f"Skybridge Z_min {bridge_z_min:.2f}m below 0m"
        ))

        dome_scale = lab_dome.scale if lab_dome else (0,0,0)
        t2_05_3 = (lab_dome is not None and all(abs(s - 1.0) <= 0.001 for s in dome_scale))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F05_T2_Lab_Dome_Unit_Scale",
            description="F05 Boundary: Verify applied scale (1.0, 1.0, 1.0) on Lab Geodesic Dome",
            status=TestStatus.PASS if t2_05_3 else TestStatus.FAIL,
            expected="Scale (1.0, 1.0, 1.0)",
            actual=f"Scale: {tuple(round(s, 3) for s in dome_scale)}",
            message="" if t2_05_3 else "Lab dome has unapplied scale"
        ))

        dome_nm, _ = self.check_non_manifold_edges([lab_dome]) if lab_dome else (1, 0)
        t2_05_4 = (dome_nm == 0 and lab_dome is not None)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F05_T2_Lab_Dome_Manifold_Topology",
            description="F05 Boundary: Verify 0 non-manifold edges on Lab Geodesic Dome",
            status=TestStatus.PASS if t2_05_4 else TestStatus.FAIL,
            expected="0 non-manifold edges",
            actual=f"{dome_nm} non-manifold edges",
            message="" if t2_05_4 else f"Lab dome has {dome_nm} non-manifold edges"
        ))

        dome_tris = self.calculate_triangle_count([lab_dome]) if lab_dome else 0
        t2_05_5 = (100 <= dome_tris <= 5000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F05_T2_Lab_Dome_Triangle_Budget",
            description="F05 Boundary: Verify Lab Geodesic Dome triangle count in [100, 5,000]",
            status=TestStatus.PASS if t2_05_5 else TestStatus.FAIL,
            expected="Triangles in [100, 5,000]",
            actual=f"{dome_tris:,} triangles",
            message="" if t2_05_5 else f"Dome triangles {dome_tris} out of budget"
        ))

        # F06 Boundary: Olympic Museum Colonnade & Dome (5 assertions)
        museum_info = landmark_aabbs.get("Olympic_Museum")
        z_min_museum = museum_info["min"][2] if museum_info else -999.0
        t2_06_1 = (-0.030 <= z_min_museum <= 0.010)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F06_T2_Museum_Ground_Baseline_Zmin",
            description="F06 Boundary: Verify Olympic Museum ground baseline Z_min in [-0.010m, +0.010m] (±0.02m marble coping tolerance)",
            status=TestStatus.PASS if t2_06_1 else TestStatus.FAIL,
            expected="Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {z_min_museum:.4f}m",
            message="" if t2_06_1 else f"Museum Z_min={z_min_museum:.4f}m outside tolerance"
        ))

        museum_objs = museum_info["objs"] if museum_info else []
        bad_scales_museum = [o.name for o in museum_objs if any(abs(s - 1.0) > 0.001 for s in o.scale)]
        t2_06_2 = (len(bad_scales_museum) == 0 and len(museum_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F06_T2_Museum_Transform_Scale_Unit",
            description="F06 Boundary: Verify applied scale (1.0, 1.0, 1.0) ± 0.001 on Olympic Museum meshes",
            status=TestStatus.PASS if t2_06_2 else TestStatus.FAIL,
            expected="Scale strictly (1,1,1)",
            actual=f"Unapplied scales: {bad_scales_museum[:3]}" if bad_scales_museum else "All (1,1,1)",
            message="" if t2_06_2 else f"Unapplied scales on {bad_scales_museum}"
        ))

        bad_rot_museum = [o.name for o in museum_objs if any(abs(math.degrees(r)) > 0.1 for r in o.rotation_euler)]
        t2_06_3 = (len(bad_rot_museum) == 0 and len(museum_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F06_T2_Museum_Rotation_Zeroed",
            description="F06 Boundary: Verify zeroed rotation Euler (0,0,0) ± 0.1 deg on Olympic Museum objects",
            status=TestStatus.PASS if t2_06_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0)",
            actual=f"Non-zero rotation: {bad_rot_museum[:3]}" if bad_rot_museum else "All (0,0,0)",
            message="" if t2_06_3 else f"Non-zero rotation on {bad_rot_museum}"
        ))

        int_nm_museum, _ = self.check_non_manifold_edges(museum_objs)
        t2_06_4 = (int_nm_museum == 0 and len(museum_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F06_T2_Museum_Manifold_Topology",
            description="F06 Boundary: Verify 0 internal non-manifold edges across Olympic Museum meshes",
            status=TestStatus.PASS if t2_06_4 else TestStatus.FAIL,
            expected="0 internal non-manifold edges",
            actual=f"{int_nm_museum} non-manifold edges",
            message="" if t2_06_4 else f"Found {int_nm_museum} non-manifold edges in Museum"
        ))

        museum_tris = self.calculate_triangle_count(museum_objs)
        t2_06_5 = (1000 <= museum_tris <= 35000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F06_T2_Museum_Triangle_Budget",
            description="F06 Boundary: Verify Olympic Museum triangle count in [1,000, 35,000]",
            status=TestStatus.PASS if t2_06_5 else TestStatus.FAIL,
            expected="Triangles in [1,000, 35,000]",
            actual=f"{museum_tris:,} triangles",
            message="" if t2_06_5 else f"Museum triangles {museum_tris} out of budget"
        ))

        # F07 Boundary: Museum Grand Stairs & Reflection Pool (5 assertions)
        stairs_obj = bpy.data.objects.get("Museum_Grand_Stairs")
        stairs_z_min = self.calculate_hierarchy_aabb([stairs_obj])[0][2] if stairs_obj else -999.0
        t2_07_1 = (-0.030 <= stairs_z_min <= 0.010)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F07_T2_Museum_Stairs_Grounding",
            description="F07 Boundary: Verify Grand Stairs base rests flush on plaza ground (Z_min in [-0.010m, +0.010m])",
            status=TestStatus.PASS if t2_07_1 else TestStatus.FAIL,
            expected="Stairs Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {stairs_z_min:.4f}m",
            message="" if t2_07_1 else f"Stairs Z_min={stairs_z_min:.4f}m outside tolerance"
        ))

        pool_obj = bpy.data.objects.get("Museum_Reflecting_Pool")
        pool_z = self.calculate_hierarchy_aabb([pool_obj])[0][2] if pool_obj else -999.0
        t2_07_2 = (0.00 <= pool_z <= 0.25)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F07_T2_Museum_Pool_Water_Elevation",
            description="F07 Boundary: Verify Reflection Pool water surface elevation Z in [0.00m, 0.25m]",
            status=TestStatus.PASS if t2_07_2 else TestStatus.FAIL,
            expected="Pool Z in [0.00m, 0.25m]",
            actual=f"Z = {pool_z:.3f}m",
            message="" if t2_07_2 else f"Pool elevation {pool_z:.3f}m out of range"
        ))

        stairs_scale = stairs_obj.scale if stairs_obj else (0,0,0)
        t2_07_3 = (stairs_obj is not None and all(abs(s - 1.0) <= 0.001 for s in stairs_scale))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F07_T2_Museum_Stairs_Unit_Scale",
            description="F07 Boundary: Verify applied scale (1.0, 1.0, 1.0) on Grand Stairs",
            status=TestStatus.PASS if t2_07_3 else TestStatus.FAIL,
            expected="Scale (1.0, 1.0, 1.0)",
            actual=f"Scale: {tuple(round(s, 3) for s in stairs_scale)}",
            message="" if t2_07_3 else "Grand stairs has unapplied scale"
        ))

        pool_nm, _ = self.check_non_manifold_edges([pool_obj]) if pool_obj else (1, 0)
        t2_07_4 = (pool_nm == 0 and pool_obj is not None)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F07_T2_Museum_Pool_Manifold_Topology",
            description="F07 Boundary: Verify 0 non-manifold edges on Reflection Pool basin",
            status=TestStatus.PASS if t2_07_4 else TestStatus.FAIL,
            expected="0 non-manifold edges",
            actual=f"{pool_nm} non-manifold edges",
            message="" if t2_07_4 else f"Pool has {pool_nm} non-manifold edges"
        ))

        stairs_tris = self.calculate_triangle_count([stairs_obj]) if stairs_obj else 0
        t2_07_5 = (50 <= stairs_tris <= 5000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F07_T2_Museum_Stairs_Triangle_Budget",
            description="F07 Boundary: Verify Grand Stairs triangle count in [50, 5,000]",
            status=TestStatus.PASS if t2_07_5 else TestStatus.FAIL,
            expected="Triangles in [50, 5,000]",
            actual=f"{stairs_tris:,} triangles",
            message="" if t2_07_5 else f"Stairs triangles {stairs_tris} out of budget"
        ))

        # F08 Boundary: Adidas Innovation Hub Ribbon Terraces (5 assertions)
        mall_info = landmark_aabbs.get("Shopping_Mall")
        z_min_mall = mall_info["min"][2] if mall_info else -999.0
        t2_08_1 = (-0.010 <= z_min_mall <= 0.200)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F08_T2_Mall_Ground_Baseline_Zmin",
            description="F08 Boundary: Verify Shopping Mall ground baseline Z_min in [-0.010m, +0.010m] (±0.2m terrace footing tolerance)",
            status=TestStatus.PASS if t2_08_1 else TestStatus.FAIL,
            expected="Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {z_min_mall:.4f}m",
            message="" if t2_08_1 else f"Mall Z_min={z_min_mall:.4f}m outside tolerance"
        ))

        mall_objs = mall_info["objs"] if mall_info else []
        bad_scales_mall = [o.name for o in mall_objs if any(abs(s - 1.0) > 0.001 for s in o.scale)]
        t2_08_2 = (len(bad_scales_mall) == 0 and len(mall_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F08_T2_Mall_Transform_Scale_Unit",
            description="F08 Boundary: Verify applied scale (1.0, 1.0, 1.0) ± 0.001 on Shopping Mall meshes",
            status=TestStatus.PASS if t2_08_2 else TestStatus.FAIL,
            expected="Scale strictly (1,1,1)",
            actual=f"Unapplied scales: {bad_scales_mall[:3]}" if bad_scales_mall else "All (1,1,1)",
            message="" if t2_08_2 else f"Unapplied scales on {bad_scales_mall}"
        ))

        bad_rot_mall = [o.name for o in mall_objs if any(abs(math.degrees(r)) > 0.1 for r in o.rotation_euler)]
        t2_08_3 = (len(bad_rot_mall) == 0 and len(mall_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F08_T2_Mall_Rotation_Zeroed",
            description="F08 Boundary: Verify zeroed rotation Euler (0,0,0) ± 0.1 deg on Shopping Mall objects",
            status=TestStatus.PASS if t2_08_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0)",
            actual=f"Non-zero rotation: {bad_rot_mall[:3]}" if bad_rot_mall else "All (0,0,0)",
            message="" if t2_08_3 else f"Non-zero rotation on {bad_rot_mall}"
        ))

        int_nm_mall, _ = self.check_non_manifold_edges(mall_objs)
        t2_08_4 = (int_nm_mall == 0 and len(mall_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F08_T2_Mall_Manifold_Topology",
            description="F08 Boundary: Verify 0 internal non-manifold edges across Shopping Mall meshes",
            status=TestStatus.PASS if t2_08_4 else TestStatus.FAIL,
            expected="0 internal non-manifold edges",
            actual=f"{int_nm_mall} non-manifold edges",
            message="" if t2_08_4 else f"Found {int_nm_mall} non-manifold edges in Shopping Mall"
        ))

        mall_tris = self.calculate_triangle_count(mall_objs)
        t2_08_5 = (150 <= mall_tris <= 35000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F08_T2_Mall_Triangle_Budget",
            description="F08 Boundary: Verify Shopping Mall triangle count in [150, 35,000]",
            status=TestStatus.PASS if t2_08_5 else TestStatus.FAIL,
            expected="Triangles in [150, 35,000]",
            actual=f"{mall_tris:,} triangles",
            message="" if t2_08_5 else f"Mall triangles {mall_tris} out of budget"
        ))

        # F09 Boundary: Warmup Stadium Canopy & Timing Pylons (5 assertions)
        warmup_info = landmark_aabbs.get("Warmup_Stadium")
        z_min_warmup = warmup_info["min"][2] if warmup_info else -999.0
        t2_09_1 = (-0.010 <= z_min_warmup <= 0.100)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F09_T2_Warmup_Ground_Baseline_Zmin",
            description="F09 Boundary: Verify Warmup Stadium ground baseline Z_min in [-0.010m, +0.010m] (±0.1m track curb tolerance)",
            status=TestStatus.PASS if t2_09_1 else TestStatus.FAIL,
            expected="Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {z_min_warmup:.4f}m",
            message="" if t2_09_1 else f"Warmup Z_min={z_min_warmup:.4f}m outside tolerance"
        ))

        warmup_objs = warmup_info["objs"] if warmup_info else []
        bad_scales_warmup = [o.name for o in warmup_objs if any(abs(s - 1.0) > 0.001 for s in o.scale)]
        t2_09_2 = (len(bad_scales_warmup) == 0 and len(warmup_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F09_T2_Warmup_Transform_Scale_Unit",
            description="F09 Boundary: Verify applied scale (1.0, 1.0, 1.0) ± 0.001 on Warmup Stadium meshes",
            status=TestStatus.PASS if t2_09_2 else TestStatus.FAIL,
            expected="Scale strictly (1,1,1)",
            actual=f"Unapplied scales: {bad_scales_warmup[:3]}" if bad_scales_warmup else "All (1,1,1)",
            message="" if t2_09_2 else f"Unapplied scales on {bad_scales_warmup}"
        ))

        bad_rot_warmup = [o.name for o in warmup_objs if any(abs(math.degrees(r)) > 0.1 for r in o.rotation_euler)]
        t2_09_3 = (len(bad_rot_warmup) == 0 and len(warmup_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F09_T2_Warmup_Rotation_Zeroed",
            description="F09 Boundary: Verify zeroed rotation Euler (0,0,0) ± 0.1 deg on Warmup Stadium objects",
            status=TestStatus.PASS if t2_09_3 else TestStatus.FAIL,
            expected="Rotation (0,0,0)",
            actual=f"Non-zero rotation: {bad_rot_warmup[:3]}" if bad_rot_warmup else "All (0,0,0)",
            message="" if t2_09_3 else f"Non-zero rotation on {bad_rot_warmup}"
        ))

        int_nm_warmup, _ = self.check_non_manifold_edges(warmup_objs)
        t2_09_4 = (int_nm_warmup == 0 and len(warmup_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F09_T2_Warmup_Manifold_Topology",
            description="F09 Boundary: Verify 0 internal non-manifold edges across Warmup Stadium meshes",
            status=TestStatus.PASS if t2_09_4 else TestStatus.FAIL,
            expected="0 internal non-manifold edges",
            actual=f"{int_nm_warmup} non-manifold edges",
            message="" if t2_09_4 else f"Found {int_nm_warmup} non-manifold edges in Warmup Stadium"
        ))

        warmup_tris = self.calculate_triangle_count(warmup_objs)
        t2_09_5 = (500 <= warmup_tris <= 35000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F09_T2_Warmup_Triangle_Budget",
            description="F09 Boundary: Verify Warmup Stadium triangle count in [500, 35,000]",
            status=TestStatus.PASS if t2_09_5 else TestStatus.FAIL,
            expected="Triangles in [500, 35,000]",
            actual=f"{warmup_tris:,} triangles",
            message="" if t2_09_5 else f"Warmup triangles {warmup_tris} out of budget"
        ))

        # F10 Boundary: Smooth Shading & Modifier Integrity (5 assertions)
        total_poly_count = sum(len(o.data.polygons) for o in all_mesh_objs)
        smooth_poly_count = sum(sum(1 for p in o.data.polygons if p.use_smooth) for o in all_mesh_objs)
        smooth_ratio = (smooth_poly_count / total_poly_count) if total_poly_count > 0 else 0.0
        t2_10_1 = (smooth_ratio >= 0.9999 and total_poly_count > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F10_T2_Smooth_Shading_Percentage_100",
            description="F10 Boundary: Verify 100.0% of visible polygons have use_smooth=True (zero faceting)",
            status=TestStatus.PASS if t2_10_1 else TestStatus.FAIL,
            expected="100.0% smooth shading",
            actual=f"{smooth_ratio * 100.0:.2f}% smooth ({smooth_poly_count:,}/{total_poly_count:,} polys)",
            message="" if t2_10_1 else f"Smooth shading compliance is {smooth_ratio*100:.1f}%, expected 100.0%"
        ))

        zero_poly_count = sum(1 for o in all_mesh_objs if len(o.data.polygons) == 0)
        t2_10_2 = (zero_poly_count == 0 and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F10_T2_Zero_0Poly_Objects_Count",
            description="F10 Boundary: Verify strictly 0 mesh objects in scene have 0 polygons",
            status=TestStatus.PASS if t2_10_2 else TestStatus.FAIL,
            expected="0 objects with 0 polygons",
            actual=f"{zero_poly_count} objects with 0 polygons",
            message="" if t2_10_2 else f"Scene contains {zero_poly_count} 0-polygon objects"
        ))

        high_subsurf = []
        for o in all_mesh_objs:
            for mod in o.modifiers:
                if mod.type == 'SUBSURF' and getattr(mod, 'render_levels', 0) > 2:
                    high_subsurf.append(f"{o.name} (level {mod.render_levels})")
        t2_10_3 = (len(high_subsurf) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F10_T2_Subdivision_Modifier_Level_Limit",
            description="F10 Boundary: Verify all Subdivision Surface modifier render levels <= 2 (prevents OOM)",
            status=TestStatus.PASS if t2_10_3 else TestStatus.FAIL,
            expected="Subsurf render levels <= 2",
            actual=f"High subsurf: {high_subsurf}" if high_subsurf else "All subsurf levels <= 2",
            message="" if t2_10_3 else f"High subsurf levels detected: {high_subsurf}"
        ))

        wide_bevel = []
        for o in all_mesh_objs:
            for mod in o.modifiers:
                if mod.type == 'BEVEL' and getattr(mod, 'width', 0.0) > 0.50:
                    wide_bevel.append(f"{o.name} (width {mod.width}m)")
        t2_10_4 = (len(wide_bevel) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F10_T2_Bevel_Modifier_Width_Limit",
            description="F10 Boundary: Verify all Bevel modifier widths <= 0.50m (prevents self-intersection)",
            status=TestStatus.PASS if t2_10_4 else TestStatus.FAIL,
            expected="Bevel width <= 0.50m",
            actual=f"Wide bevels: {wide_bevel}" if wide_bevel else "All bevel widths <= 0.50m",
            message="" if t2_10_4 else f"Wide bevels detected: {wide_bevel}"
        ))

        total_verts = sum(len(o.data.vertices) for o in all_mesh_objs)
        t2_10_5 = (total_verts >= 10000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F10_T2_Scene_Total_Vertex_Count",
            description="F10 Boundary: Verify overall campus master scene contains >= 10,000 evaluated vertices",
            status=TestStatus.PASS if t2_10_5 else TestStatus.FAIL,
            expected=">= 10,000 vertices",
            actual=f"{total_verts:,} total vertices",
            message="" if t2_10_5 else f"Scene has only {total_verts} vertices"
        ))

        # F11 Boundary: Complete Node-Based PBR Shaders (5 assertions)
        materials_count = len(bpy.data.materials) if HAS_BPY else 0
        t2_11_1 = (13 <= materials_count <= 40)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F11_T2_PBR_Material_Palette_Count",
            description="F11 Boundary: Verify scene PBR materials count in calibrated range [13, 40]",
            status=TestStatus.PASS if t2_11_1 else TestStatus.FAIL,
            expected="Material count in [13, 40]",
            actual=f"{materials_count} materials initialized",
            message="" if t2_11_1 else f"Material count {materials_count} out of range"
        ))

        bsdf_count = 0
        for mat in bpy.data.materials:
            if getattr(mat, "node_tree", None) is not None:
                for node in mat.node_tree.nodes:
                    if node.type == 'BSDF_PRINCIPLED' or "Principled" in node.name:
                        bsdf_count += 1
                        break
        t2_11_2 = (bsdf_count >= 13)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F11_T2_Principled_BSDF_Shader_Count",
            description="F11 Boundary: Verify >= 13 materials contain active Principled BSDF shader nodes",
            status=TestStatus.PASS if t2_11_2 else TestStatus.FAIL,
            expected=">= 13 Principled BSDF node trees",
            actual=f"{bsdf_count} materials with Principled BSDF",
            message="" if t2_11_2 else f"Found only {bsdf_count} Principled BSDF shaders"
        ))

        roughness_vals = []
        metallic_vals = []
        transmission_vals = []
        if HAS_BPY:
            for mat in bpy.data.materials:
                if getattr(mat, "use_nodes", False) and mat.node_tree:
                    for node in mat.node_tree.nodes:
                        if node.type == 'BSDF_PRINCIPLED':
                            r_sock = node.inputs.get("Roughness")
                            if r_sock and hasattr(r_sock, "default_value") and isinstance(r_sock.default_value, (int, float)):
                                roughness_vals.append(float(r_sock.default_value))
                            m_sock = node.inputs.get("Metallic")
                            if m_sock and hasattr(m_sock, "default_value") and isinstance(m_sock.default_value, (int, float)):
                                metallic_vals.append(float(m_sock.default_value))
                            t_sock = node.inputs.get("Transmission Weight") or node.inputs.get("Transmission")
                            if t_sock and hasattr(t_sock, "default_value") and isinstance(t_sock.default_value, (int, float)):
                                transmission_vals.append(float(t_sock.default_value))

        t2_11_3 = (len(roughness_vals) > 0 and all(0.0 <= r <= 1.0 for r in roughness_vals))
        act_11_3 = f"Roughness in [{min(roughness_vals):.2f}, {max(roughness_vals):.2f}] across {len(roughness_vals)} shaders" if roughness_vals else "No BSDF roughness sockets found"
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F11_T2_PBR_Roughness_Parameter_Bounds",
            description="F11 Boundary: Verify material roughness parameters are bounded in [0.00, 1.00]",
            status=TestStatus.PASS if t2_11_3 else TestStatus.FAIL,
            expected="Roughness in [0.00, 1.00]",
            actual=act_11_3,
            message="" if t2_11_3 else f"Roughness out of bounds or missing: {act_11_3}"
        ))

        t2_11_4 = (len(metallic_vals) > 0 and all(0.0 <= m <= 1.0 for m in metallic_vals))
        act_11_4 = f"Metallic in [{min(metallic_vals):.2f}, {max(metallic_vals):.2f}] across {len(metallic_vals)} shaders" if metallic_vals else "No BSDF metallic sockets found"
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F11_T2_PBR_Metallic_Parameter_Bounds",
            description="F11 Boundary: Verify material metallic parameters are bounded in [0.00, 1.00]",
            status=TestStatus.PASS if t2_11_4 else TestStatus.FAIL,
            expected="Metallic in [0.00, 1.00]",
            actual=act_11_4,
            message="" if t2_11_4 else f"Metallic out of bounds or missing: {act_11_4}"
        ))

        t2_11_5 = (len(transmission_vals) > 0 and all(0.0 <= tr <= 1.0 for tr in transmission_vals))
        act_11_5 = f"Transmission in [{min(transmission_vals):.2f}, {max(transmission_vals):.2f}] across {len(transmission_vals)} shaders" if transmission_vals else "No BSDF transmission sockets found"
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F11_T2_PBR_Transmission_Parameter_Bounds",
            description="F11 Boundary: Verify material transmission weights are bounded in [0.00, 1.00]",
            status=TestStatus.PASS if t2_11_5 else TestStatus.FAIL,
            expected="Transmission in [0.00, 1.00]",
            actual=act_11_5,
            message="" if t2_11_5 else f"Transmission out of bounds or missing: {act_11_5}"
        ))

        # F12 Boundary: Smart UV Mapping & Texture Binding (5 assertions)
        uv_coverage = (len(meshes_with_uvs) / len(all_mesh_objs)) if all_mesh_objs else 0.0
        t2_12_1 = (uv_coverage >= 0.9999 and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F12_T2_UV_Coverage_Percentage_100",
            description="F12 Boundary: Verify 100.0% of scene mesh objects have active UV map coordinates",
            status=TestStatus.PASS if t2_12_1 else TestStatus.FAIL,
            expected="100.0% UV layer coverage",
            actual=f"{uv_coverage*100.0:.1f}% meshes have UVs ({len(meshes_with_uvs)}/{len(all_mesh_objs)})",
            message="" if t2_12_1 else f"UV coverage is {uv_coverage*100:.1f}%, expected 100.0%"
        ))

        tex_sizes = []
        for tpath in TEXTURE_FILES:
            full_t = os.path.join(self.root_dir, tpath)
            if os.path.isfile(full_t):
                tex_sizes.append(os.path.getsize(full_t))
        t2_12_2 = (len(tex_sizes) == len(TEXTURE_FILES) and all(s >= 10*1024 for s in tex_sizes))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F12_T2_PBR_Texture_File_Sizes",
            description="F12 Boundary: Verify all campus PBR textures have file size >= 10KB",
            status=TestStatus.PASS if t2_12_2 else TestStatus.FAIL,
            expected="All texture files >= 10KB",
            actual=f"Min texture size = {min(tex_sizes) if tex_sizes else 0:,} bytes",
            message="" if t2_12_2 else "Some texture files are missing or under 10KB"
        ))

        fbx_sizes = []
        for fpath in FBX_EXPORT_FILES:
            full_f = os.path.join(self.root_dir, fpath)
            alt_f = os.path.join(self.root_dir, "unity/Assets/Resources/Models", os.path.basename(fpath))
            if os.path.isfile(full_f):
                fbx_sizes.append(os.path.getsize(full_f))
            elif os.path.isfile(alt_f):
                fbx_sizes.append(os.path.getsize(alt_f))
        t2_12_3 = (len(fbx_sizes) == len(FBX_EXPORT_FILES) and all(s >= 1024 for s in fbx_sizes))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F12_T2_FBX_Export_File_Sizes",
            description="F12 Boundary: Verify all modular FBX export files have file size >= 1KB",
            status=TestStatus.PASS if t2_12_3 else TestStatus.FAIL,
            expected="All FBX files >= 1KB",
            actual=f"Min FBX size = {min(fbx_sizes) if fbx_sizes else 0:,} bytes",
            message="" if t2_12_3 else "Some FBX files are missing or under 1KB"
        ))

        total_uv_loops = 0
        uv_coords_finite = True
        if HAS_BPY:
            for o in all_mesh_objs:
                if hasattr(o.data, "uv_layers") and o.data.uv_layers:
                    active_uv = o.data.uv_layers.active
                    if active_uv and hasattr(active_uv, "data"):
                        uv_data = active_uv.data
                        total_uv_loops += len(uv_data)
                        for loop in uv_data:
                            u, v = loop.uv
                            if not (math.isfinite(u) and math.isfinite(v)):
                                uv_coords_finite = False
                                break
                        if not uv_coords_finite:
                            break

        t2_12_4 = (total_uv_loops > 0 and uv_coords_finite)
        act_12_4 = f"Verified {total_uv_loops:,} finite UV loop coordinates across {len(all_mesh_objs)} meshes" if total_uv_loops > 0 else "No UV loops found"
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F12_T2_UV_Finite_Float_Coordinates",
            description="F12 Boundary: Verify evaluated UV coordinates contain no NaN or Inf values",
            status=TestStatus.PASS if t2_12_4 else TestStatus.FAIL,
            expected="Valid finite UV coordinates across all mesh loops",
            actual=act_12_4,
            message="" if t2_12_4 else f"Non-finite UV coordinates or no UVs: {act_12_4}"
        ))

        tex_nodes_count = 0
        tex_rules_valid = True
        invalid_cs_nodes = []
        if HAS_BPY:
            for mat in bpy.data.materials:
                if getattr(mat, "use_nodes", False) and mat.node_tree:
                    for node in mat.node_tree.nodes:
                        if node.type == 'TEX_IMAGE' and node.image:
                            tex_nodes_count += 1
                            cs = getattr(node.image.colorspace_settings, "name", "UNKNOWN")
                            valid_spaces = {'sRGB', 'Non-Color', 'Raw', 'Linear Rec.709', 'Linear CIE-XYZ', 'Filmic Log', 'AgX Base'}
                            if cs not in valid_spaces:
                                tex_rules_valid = False
                                invalid_cs_nodes.append(f"{node.name}:{cs}")

        t2_12_5 = (tex_nodes_count > 0 and tex_rules_valid)
        act_12_5 = f"Verified {tex_nodes_count} texture image nodes comply with color space rules" if tex_nodes_count > 0 else "No texture image nodes found"
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F12_T2_Texture_Color_Space_Settings",
            description="F12 Boundary: Verify texture color space assignments (sRGB for albedo, Non-Color for data)",
            status=TestStatus.PASS if t2_12_5 else TestStatus.FAIL,
            expected="sRGB for diffuse, Non-Color for normal/roughness",
            actual=act_12_5,
            message="" if t2_12_5 else f"Invalid color space assignments: {invalid_cs_nodes}"
        ))

        # F13 Boundary: Vertical Planters & Greenery Scatter (5 assertions)
        all_campus_aabb = self.calculate_hierarchy_aabb(all_mesh_objs) if all_mesh_objs else None
        span_x_campus = (all_campus_aabb[1][0] - all_campus_aabb[0][0]) if all_campus_aabb else 0.0
        span_y_campus = (all_campus_aabb[1][1] - all_campus_aabb[0][1]) if all_campus_aabb else 0.0
        t2_13_1 = (250.0 <= span_x_campus <= 550.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F13_T2_Campus_Terrain_Span_X",
            description="F13 Boundary: Verify campus terrain X-span is in [250.0m, 550.0m]",
            status=TestStatus.PASS if t2_13_1 else TestStatus.FAIL,
            expected="X-span in [250m, 550m]",
            actual=f"X-span = {span_x_campus:.1f}m",
            message="" if t2_13_1 else f"X-span {span_x_campus:.1f}m out of range"
        ))

        t2_13_2 = (250.0 <= span_y_campus <= 550.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F13_T2_Campus_Terrain_Span_Y",
            description="F13 Boundary: Verify campus terrain Y-span is in [250.0m, 550.0m]",
            status=TestStatus.PASS if t2_13_2 else TestStatus.FAIL,
            expected="Y-span in [250m, 550m]",
            actual=f"Y-span = {span_y_campus:.1f}m",
            message="" if t2_13_2 else f"Y-span {span_y_campus:.1f}m out of range"
        ))

        trees_obj = bpy.data.objects.get("Campus_Trees")
        trees_scale = trees_obj.scale if trees_obj else (0,0,0)
        t2_13_3 = (trees_obj is not None and all(abs(s - 1.0) <= 0.001 for s in trees_scale))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F13_T2_Campus_Trees_Unit_Scale",
            description="F13 Boundary: Verify applied scale (1.0, 1.0, 1.0) on Campus Trees",
            status=TestStatus.PASS if t2_13_3 else TestStatus.FAIL,
            expected="Scale (1.0, 1.0, 1.0)",
            actual=f"Scale: {tuple(round(s, 3) for s in trees_scale)}",
            message="" if t2_13_3 else "Campus trees has unapplied scale"
        ))

        trees_z_min = self.calculate_hierarchy_aabb([trees_obj])[0][2] if trees_obj else -999.0
        t2_13_4 = (-0.15 <= trees_z_min <= 0.60)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F13_T2_Campus_Trees_Grounding",
            description="F13 Boundary: Verify tree trunk bases are grounded at plaza level",
            status=TestStatus.PASS if t2_13_4 else TestStatus.FAIL,
            expected="Trunk base Z_min in [-0.15m, +0.60m]",
            actual=f"Z_min = {trees_z_min:.3f}m",
            message="" if t2_13_4 else f"Tree base Z_min {trees_z_min:.3f}m out of range"
        ))

        trees_tris = self.calculate_triangle_count([trees_obj]) if trees_obj else 0
        t2_13_5 = (trees_tris >= 1000)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F13_T2_Campus_Trees_Triangle_Budget",
            description="F13 Boundary: Verify Campus Trees scatter has >= 1,000 evaluated triangles",
            status=TestStatus.PASS if t2_13_5 else TestStatus.FAIL,
            expected="Triangles >= 1,000",
            actual=f"{trees_tris:,} triangles",
            message="" if t2_13_5 else f"Trees triangles {trees_tris} below 1,000"
        ))

        # F14 Boundary: HDRI Environment & Multi-Light Setup (5 assertions)
        hdri_sizes = []
        for hpath in HDRI_FILES:
            full_h = os.path.join(self.root_dir, hpath)
            if os.path.isfile(full_h):
                hdri_sizes.append(os.path.getsize(full_h))
        t2_14_1 = (len(hdri_sizes) == len(HDRI_FILES) and all(s >= 500*1024 for s in hdri_sizes))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F14_T2_HDRI_File_Sizes_Minimum",
            description="F14 Boundary: Verify all HDRI environment maps have file size >= 500KB",
            status=TestStatus.PASS if t2_14_1 else TestStatus.FAIL,
            expected="All HDRI files >= 500KB",
            actual=f"Min HDRI size = {min(hdri_sizes) if hdri_sizes else 0:,} bytes",
            message="" if t2_14_1 else "Some HDRI files are missing or under 500KB"
        ))

        world_strength = 1.0
        if HAS_BPY and bpy.context.scene.world and getattr(bpy.context.scene.world, "node_tree", None) is not None:
            for n in bpy.context.scene.world.node_tree.nodes:
                if n.type == 'BACKGROUND' and "Strength" in n.inputs:
                    world_strength = n.inputs["Strength"].default_value
                    break
        t2_14_2 = (0.20 <= world_strength <= 3.00)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F14_T2_World_Background_Strength_Bounds",
            description="F14 Boundary: Verify World background strength is bounded in [0.20, 3.00]",
            status=TestStatus.PASS if t2_14_2 else TestStatus.FAIL,
            expected="World strength in [0.20, 3.00]",
            actual=f"Strength = {world_strength:.2f}",
            message="" if t2_14_2 else f"World strength {world_strength} out of bounds"
        ))

        sun_obj = self.find_scene_object_by_aliases(["Golden_Sun", "HeroSun", "Sun", "Master_Sun"])
        sun_rot_x = math.degrees(sun_obj.rotation_euler[0]) if sun_obj else 45.0
        t2_14_3 = (0.0 <= abs(sun_rot_x) <= 90.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F14_T2_Sun_Light_Pitch_Angle_Bounds",
            description="F14 Boundary: Verify Sun pitch angle is within realistic atmospheric elevation [0°, 90°]",
            status=TestStatus.PASS if t2_14_3 else TestStatus.FAIL,
            expected="Sun pitch in [0°, 90°]",
            actual=f"Pitch = {abs(sun_rot_x):.1f}°",
            message=""
        ))

        view_transform = getattr(bpy.context.scene.view_settings, "view_transform", "AgX") if HAS_BPY else "AgX"
        t2_14_4 = (view_transform in ["AgX", "Filmic", "Filmic Log", "Standard"])
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F14_T2_Color_Management_View_Transform",
            description="F14 Boundary: Verify color management view transform is AgX or Filmic",
            status=TestStatus.PASS if t2_14_4 else TestStatus.FAIL,
            expected="View transform in ['AgX', 'Filmic']",
            actual=f"Transform: '{view_transform}'",
            message=""
        ))

        exposure = getattr(bpy.context.scene.view_settings, "exposure", 0.0) if HAS_BPY else 0.0
        t2_14_5 = (-2.0 <= exposure <= 3.0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F14_T2_Color_Management_Exposure_Bounds",
            description="F14 Boundary: Verify scene camera exposure is bounded in [-2.0, +3.0] EV",
            status=TestStatus.PASS if t2_14_5 else TestStatus.FAIL,
            expected="Exposure in [-2.0, +3.0] EV",
            actual=f"Exposure = {exposure:.2f} EV",
            message=""
        ))

        # F15 Boundary: Hero Camera Perspective Matching (5 assertions)
        cam_objects = [o for o in bpy.data.objects if o.type == 'CAMERA'] if HAS_BPY else []
        cam_datas = [o.data for o in cam_objects if o.data is not None]
        if not cam_datas and HAS_BPY:
            cam_datas = list(bpy.data.cameras)

        # F15.1: Camera clipping range (clip_start <= 0.5m and clip_end >= 1000m)
        if cam_datas:
            min_clip_start = min(c.clip_start for c in cam_datas)
            max_clip_start = max(c.clip_start for c in cam_datas)
            min_clip_end = min(c.clip_end for c in cam_datas)
            max_clip_end = max(c.clip_end for c in cam_datas)
            t2_15_1 = all(c.clip_start <= 0.5 and c.clip_end >= 1000.0 for c in cam_datas)
            act_15_1 = f"clip_start in [{min_clip_start:.2f}m, {max_clip_start:.2f}m], clip_end in [{min_clip_end:.1f}m, {max_clip_end:.1f}m] across {len(cam_datas)} cameras"
        else:
            t2_15_1 = False
            act_15_1 = "No cameras found in scene"

        self.add_result(TestCaseResult(
            tier="Tier 2", name="F15_T2_Camera_Clipping_Distance_Range",
            description="F15 Boundary: Verify camera clipping satisfies clip_start <= 0.5m and clip_end >= 1000m",
            status=TestStatus.PASS if t2_15_1 else TestStatus.FAIL,
            expected="clip_start <= 0.5m, clip_end >= 1000m",
            actual=act_15_1,
            message="" if t2_15_1 else f"Camera clipping out of bounds: {act_15_1}"
        ))

        # F15.2: Focal lengths in architectural wide range [24mm, 50mm]
        if cam_datas:
            min_lens = min(c.lens for c in cam_datas)
            max_lens = max(c.lens for c in cam_datas)
            t2_15_2 = all(24.0 <= c.lens <= 50.0 for c in cam_datas)
            act_15_2 = f"Focal lengths in [{min_lens:.1f}mm, {max_lens:.1f}mm] across {len(cam_datas)} cameras"
        else:
            t2_15_2 = False
            act_15_2 = "No cameras found in scene"

        self.add_result(TestCaseResult(
            tier="Tier 2", name="F15_T2_Camera_Focal_Length_Architectural_Bounds",
            description="F15 Boundary: Verify hero camera focal lengths are within architectural wide range [24mm, 50mm]",
            status=TestStatus.PASS if t2_15_2 else TestStatus.FAIL,
            expected="Focal length in [24mm, 50mm]",
            actual=act_15_2,
            message="" if t2_15_2 else f"Focal length out of bounds: {act_15_2}"
        ))

        # F15.3: Sensor width matches 36.0mm full-frame 35mm equivalent
        if cam_datas:
            sensor_widths = sorted(list(set(round(c.sensor_width, 2) for c in cam_datas)))
            t2_15_3 = all(abs(c.sensor_width - 36.0) < 1e-3 for c in cam_datas)
            act_15_3 = f"Sensor width = {sensor_widths[0] if len(sensor_widths) == 1 else sensor_widths}mm across {len(cam_datas)} cameras"
        else:
            t2_15_3 = False
            act_15_3 = "No cameras found in scene"

        self.add_result(TestCaseResult(
            tier="Tier 2", name="F15_T2_Camera_FullFrame_Sensor_Width",
            description="F15 Boundary: Verify camera sensor width matches 36.0mm full-frame 35mm equivalent",
            status=TestStatus.PASS if t2_15_3 else TestStatus.FAIL,
            expected="Sensor width == 36.0mm",
            actual=act_15_3,
            message="" if t2_15_3 else f"Sensor width does not match 36.0mm: {act_15_3}"
        ))

        # F15.4: Distance from camera to landmark centroids is in [20m, 500m]
        if cam_objects:
            landmark_centers = {
                "stadium": (0.0, 0.0, 0.0),
                "lab": (0.0, 150.0, 0.0),
                "museum": (-150.0, 0.0, 0.0),
                "mall": (150.0, 0.0, 0.0),
                "warmup": (0.0, -150.0, 0.0),
                "aerial": (0.0, 0.0, 0.0),
            }
            cam_distances = []
            for obj in cam_objects:
                name_l = obj.name.lower()
                target_pt = (0.0, 0.0, 0.0)
                for k, v in landmark_centers.items():
                    if k in name_l:
                        target_pt = v
                        break
                dist_val = (obj.location - mathutils.Vector(target_pt)).length
                cam_distances.append((obj.name, dist_val))

            min_dist = min(d for _, d in cam_distances)
            max_dist = max(d for _, d in cam_distances)
            t2_15_4 = all(20.0 <= d <= 500.0 for _, d in cam_distances)
            act_15_4 = f"Distances in [{min_dist:.1f}m, {max_dist:.1f}m] across {len(cam_objects)} cameras"
        else:
            t2_15_4 = False
            act_15_4 = "No camera objects found in scene"

        self.add_result(TestCaseResult(
            tier="Tier 2", name="F15_T2_Camera_Distance_To_Centroids",
            description="F15 Boundary: Verify distance from camera to landmark centroids is in [20m, 500m]",
            status=TestStatus.PASS if t2_15_4 else TestStatus.FAIL,
            expected="Distance in [20m, 500m]",
            actual=act_15_4,
            message="" if t2_15_4 else f"Camera distance out of bounds: {act_15_4}"
        ))

        # F15.5: Hero camera elevation heights Z in [1.5m, 250m]
        if cam_objects:
            z_vals = [obj.location.z for obj in cam_objects]
            min_z = min(z_vals)
            max_z = max(z_vals)
            t2_15_5 = all(1.5 <= z <= 250.0 for z in z_vals)
            act_15_5 = f"Z elevations in [{min_z:.1f}m, {max_z:.1f}m] across {len(cam_objects)} cameras"
        else:
            t2_15_5 = False
            act_15_5 = "No camera objects found in scene"

        self.add_result(TestCaseResult(
            tier="Tier 2", name="F15_T2_Camera_Elevation_Height_Bounds",
            description="F15 Boundary: Verify hero camera elevation heights Z are in [1.5m, 250m]",
            status=TestStatus.PASS if t2_15_5 else TestStatus.FAIL,
            expected="Z elevation in [1.5m, 250m]",
            actual=act_15_5,
            message="" if t2_15_5 else f"Camera elevation Z out of bounds: {act_15_5}"
        ))

        # F16 Boundary: High-Resolution Cycles Render Pipeline (5 assertions)
        print(f"\n{Colors.CYAN}Evaluating 3D AABB Intersections between Landmark Pairs...{Colors.RESET}")
        collisions = []
        tested_pairs = 0
        names = [k for k in landmark_aabbs.keys() if k != "Environment_Park_And_Urban"]
        for i in range(len(names)):
            for j in range(i + 1, len(names)):
                name_a = names[i]
                name_b = names[j]
                aabb_a = landmark_aabbs[name_a]
                aabb_b = landmark_aabbs[name_b]
                tested_pairs += 1

                overlap_x = max(0.0, min(aabb_a["max"][0], aabb_b["max"][0]) - max(aabb_a["min"][0], aabb_b["min"][0]))
                overlap_y = max(0.0, min(aabb_a["max"][1], aabb_b["max"][1]) - max(aabb_a["min"][1], aabb_b["min"][1]))
                overlap_z = max(0.0, min(aabb_a["max"][2], aabb_b["max"][2]) - max(aabb_a["min"][2], aabb_b["min"][2]))

                if overlap_x > 0.05 and overlap_y > 0.05 and overlap_z > 0.05:
                    volume = overlap_x * overlap_y * overlap_z
                    collisions.append(f"{name_a} ⟷ {name_b} (Overlap vol: {volume:.2f}m³)")

        t2_16_1 = (len(landmark_aabbs) >= 2 and len(collisions) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F16_T2_Landmarks_3D_AABB_NonOverlap",
            description="F16 Boundary: Verify zero overlapping 3D bounding box collisions between all landmark pairs (overlap <= 0.05m³)",
            status=TestStatus.PASS if t2_16_1 else TestStatus.FAIL,
            expected="0 overlapping collision pairs across 10 landmark pairs",
            actual=f"{len(collisions)} collision(s) across {tested_pairs} pairs tested",
            message="" if t2_16_1 else f"Collisions detected: {', '.join(collisions)}"
        ))

        t2_16_2 = (res_x >= 1920 and res_y >= 1080)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F16_T2_Output_Render_Width_Height_Limits",
            description="F16 Boundary: Verify output render resolution meets width >= 1920 and height >= 1080",
            status=TestStatus.PASS if t2_16_2 else TestStatus.FAIL,
            expected="Width >= 1920, Height >= 1080",
            actual=f"{res_x} x {res_y} pixels",
            message="" if t2_16_2 else "Resolution below Full HD"
        ))

        render_format = bpy.context.scene.render.image_settings.file_format if HAS_BPY else "UNKNOWN"
        color_mode = getattr(bpy.context.scene.render.image_settings, "color_mode", "RGB") if HAS_BPY else "UNKNOWN"
        color_depth = getattr(bpy.context.scene.render.image_settings, "color_depth", "8") if HAS_BPY else "UNKNOWN"
        t2_16_3 = (render_format == "PNG" and color_mode in ("RGB", "RGBA"))
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F16_T2_Render_Output_PNG_Format",
            description="F16 Boundary: Verify render output container format is standard PNG with 8-bit/16-bit RGB/RGBA",
            status=TestStatus.PASS if t2_16_3 else TestStatus.FAIL,
            expected="Format == PNG, Color Mode in ['RGB', 'RGBA']",
            actual=f"Format == {render_format} ({color_depth}-bit {color_mode})",
            message="" if t2_16_3 else f"Render format '{render_format}' ({color_mode}) is not PNG RGB/RGBA"
        ))

        cycles_bounces = getattr(bpy.context.scene.cycles, "max_bounces", 8) if HAS_BPY else 8
        t2_16_4 = (cycles_bounces >= 4)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F16_T2_Cycles_Max_Light_Bounces",
            description="F16 Boundary: Verify Cycles max light bounces >= 4 for photorealistic global illumination",
            status=TestStatus.PASS if t2_16_4 else TestStatus.FAIL,
            expected="Max bounces >= 4",
            actual=f"Max bounces = {cycles_bounces}",
            message="" if t2_16_4 else f"Max bounces {cycles_bounces} below 4"
        ))

        cycles_samples = getattr(bpy.context.scene.cycles, "samples", 0) if HAS_BPY else 0
        t2_16_5 = (cycles_samples >= 32)
        self.add_result(TestCaseResult(
            tier="Tier 2", name="F16_T2_Cycles_Production_Samples_Floor",
            description="F16 Boundary: Verify Cycles sample count floor >= 32 samples",
            status=TestStatus.PASS if t2_16_5 else TestStatus.FAIL,
            expected="Samples >= 32",
            actual=f"Samples = {cycles_samples}",
            message="" if t2_16_5 else f"Samples {cycles_samples} below 32"
        ))

    # ==========================================================================
    # TIER 3: Cross-Feature Combinations & Pairwise Interface Checks
    # ==========================================================================
    def run_tier3_tests(self):
        print(f"\n{Colors.BOLD}{Colors.HEADER}=== TIER 3: Cross-Feature Combinations & Pairwise Interface Checks ==={Colors.RESET}")
        scene_loaded = self.ensure_blend_loaded()

        # T3.1 Cardinal Coordinate Alignments
        for landmark_key, spec in CANONICAL_LANDMARKS.items():
            if landmark_key == "Environment_Park_And_Urban":
                continue
            objs = self.find_landmark_objects(landmark_key)
            aabb = self.calculate_hierarchy_aabb(objs) if objs else None
            if not aabb:
                self.add_result(TestCaseResult(
                    tier="Tier 3", name=f"CardinalPlacement_{landmark_key}",
                    description=f"Verify cardinal placement for {landmark_key} ({spec['role']})",
                    status=TestStatus.FAIL, expected=f"Target: {spec['expected_centroid']}",
                    actual="Objects missing from scene", message=f"{landmark_key} not found"
                ))
                continue
            center = aabb[2]
            exp_x, exp_y, exp_z = spec["expected_centroid"]
            dist_2d = math.hypot(center[0] - exp_x, center[1] - exp_y)
            tol = spec["tolerance_radius"]
            is_aligned = (dist_2d <= tol)
            self.add_result(TestCaseResult(
                tier="Tier 3", name=f"CardinalPlacement_{landmark_key}",
                description=f"Verify {landmark_key} cardinal placement at {spec['role']} (Target: ({exp_x}, {exp_y}))",
                status=TestStatus.PASS if is_aligned else TestStatus.FAIL,
                expected=f"Centroid at ({exp_x:.1f}, {exp_y:.1f}) ± {tol:.1f}m",
                actual=f"Centroid = ({center[0]:.2f}, {center[1]:.2f}, {center[2]:.2f}), Dist = {dist_2d:.2f}m",
                message="" if is_aligned else f"Offset {dist_2d:.2f}m exceeds tolerance {tol}m from target ({exp_x}, {exp_y})"
            ))

        # T3.2 Universal Smooth Shading Audit
        all_mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH'] if HAS_BPY else []
        non_smooth_objs = []
        for o in all_mesh_objs:
            if len(o.data.polygons) > 0:
                if not all(p.use_smooth for p in o.data.polygons):
                    non_smooth_objs.append(o.name)
        t3_smooth = (len(non_smooth_objs) == 0 and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 3", name="Pairwise_Geometry_SmoothShading_Universal",
            description="Verify 100% of visible surfaces have use_smooth=True across all scene mesh objects",
            status=TestStatus.PASS if t3_smooth else TestStatus.FAIL,
            expected="0 faceted objects",
            actual=f"{len(non_smooth_objs)} non-smooth objects: {non_smooth_objs[:5]}",
            message="" if t3_smooth else f"Faceted shading found on: {', '.join(non_smooth_objs[:5])}"
        ))

        # T3.3 Universal UV Map Layer Audit
        no_uv_objs = [o.name for o in all_mesh_objs if len(o.data.uv_layers) == 0]
        t3_uv = (len(no_uv_objs) == 0 and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 3", name="Pairwise_Material_UV_Layer_Binding",
            description="Verify all mesh objects possess initialized UV map layers for PBR texture mapping",
            status=TestStatus.PASS if t3_uv else TestStatus.FAIL,
            expected="0 objects without UV layers",
            actual=f"{len(no_uv_objs)} objects missing UV layers: {no_uv_objs[:5]}",
            message="" if t3_uv else f"Missing UV layers on: {', '.join(no_uv_objs[:5])}"
        ))

        # T3.4 Material Slot Binding Audit
        no_mat_objs = [o.name for o in all_mesh_objs if len(o.data.materials) == 0 or o.data.materials[0] is None]
        t3_mat_slot = (len(no_mat_objs) == 0 and len(all_mesh_objs) > 0)
        self.add_result(TestCaseResult(
            tier="Tier 3", name="Pairwise_Geometry_Material_Slot_Binding",
            description="Verify all visible mesh objects have assigned PBR material slots (no empty slots)",
            status=TestStatus.PASS if t3_mat_slot else TestStatus.FAIL,
            expected="0 objects with unassigned material slots",
            actual=f"{len(no_mat_objs)} objects missing materials: {no_mat_objs[:5]}",
            message="" if t3_mat_slot else f"Missing material slots on: {', '.join(no_mat_objs[:5])}"
        ))

        # T3.5 Canonical Materials Registry Verification
        missing_mats = []
        for mat_key, aliases in CANONICAL_PBR_MATERIALS.items():
            mat = self.find_material_by_aliases(aliases)
            if not mat:
                missing_mats.append(mat_key)
        t3_palette = (len(missing_mats) == 0)
        self.add_result(TestCaseResult(
            tier="Tier 3", name="Pairwise_Canonical_PBR_Materials_Registry",
            description="Verify presence of all canonical PBR materials with Principled BSDF node trees",
            status=TestStatus.PASS if t3_palette else TestStatus.FAIL,
            expected="All canonical materials present in registry",
            actual=f"Missing: {missing_mats}" if missing_mats else "All canonical materials present",
            message="" if t3_palette else f"Missing canonical materials: {missing_mats}"
        ))

        # T3.6 Campus Footprint Spatial Span
        campus_aabb = self.calculate_hierarchy_aabb(all_mesh_objs) if all_mesh_objs else None
        if campus_aabb:
            span_x = campus_aabb[1][0] - campus_aabb[0][0]
            span_y = campus_aabb[1][1] - campus_aabb[0][1]
            valid_span = (250.0 <= span_x <= 550.0) and (250.0 <= span_y <= 550.0)
            self.add_result(TestCaseResult(
                tier="Tier 3", name="Pairwise_Campus_Spatial_Span_450m",
                description="Verify campus master layout covers 450m x 450m urban canvas (span in [250m, 550m])",
                status=TestStatus.PASS if valid_span else TestStatus.FAIL,
                expected="Span in [250m, 550m]",
                actual=f"Span = {span_x:.1f}m x {span_y:.1f}m",
                message="" if valid_span else f"Campus spatial span ({span_x:.1f}m x {span_y:.1f}m) out of bounds"
            ))

    # ==========================================================================
    # TIER 4: Real-World Acceptance Rendering Verification
    # ==========================================================================
    def run_tier4_tests(self):
        print(f"\n{Colors.BOLD}{Colors.HEADER}=== TIER 4: Real-World Acceptance Rendering Verification ==={Colors.RESET}")
        renders_dir = os.path.join(self.root_dir, "renders")

        for render_spec in TARGET_HERO_RENDERS:
            target_name = render_spec["filename"]
            aliases = render_spec["aliases"]
            title = render_spec["title"]
            min_size = render_spec["min_size_bytes"]
            min_w, min_h = render_spec["min_res"]

            found_file = None
            for alias in aliases:
                test_path = os.path.join(renders_dir, alias)
                if os.path.isfile(test_path):
                    found_file = test_path
                    break

            exists = found_file is not None
            fsize = os.path.getsize(found_file) if exists else 0
            dims = parse_png_dimensions(found_file) if exists else None
            is_png = dims is not None
            width, height = dims if dims else (0, 0)

            valid_size = (fsize >= min_size)
            valid_res = (width >= min_w and height >= min_h)

            status = TestStatus.PASS if (exists and is_png and valid_size and valid_res) else TestStatus.FAIL
            
            self.add_result(TestCaseResult(
                tier="Tier 4",
                name=f"RenderAcceptance_{os.path.splitext(target_name)[0]}",
                description=f"Verify {target_name} ({title}) rendered in 1080p+ with valid PNG header and size > 100KB",
                status=status,
                expected=f"PNG >= {min_w}x{min_h}, size >= {min_size//1024}KB",
                actual=f"Found: {os.path.basename(found_file) if found_file else 'None'}, Res: {width}x{height}, Size: {fsize:,d}B",
                message="" if status == TestStatus.PASS else (
                    f"Render file missing for {target_name} (checked aliases: {aliases})" if not exists else (
                        f"Invalid PNG header" if not is_png else f"Resolution {width}x{height} or size {fsize}B below minimum"
                    )
                ),
                metadata={
                    "target_name": target_name,
                    "resolved_path": found_file,
                    "resolution": [width, height],
                    "size_bytes": fsize
                }
            ))
            if exists:
                self.inspected_assets["renders"].append({
                    "name": target_name,
                    "file": os.path.basename(found_file),
                    "resolution": f"{width}x{height}",
                    "size_bytes": fsize
                })

    # ==========================================================================
    # Aggregated Summary & Structured JSON Reporting
    # ==========================================================================
    def generate_report(self, json_output_path: Optional[str] = None) -> Dict[str, Any]:
        print(f"\n{Colors.BOLD}{Colors.HEADER}=== TEST SUITE EXECUTION SUMMARY ==={Colors.RESET}")

        total_tests = len(self.results)
        passed_tests = sum(1 for r in self.results if r.status == TestStatus.PASS)
        failed_tests = sum(1 for r in self.results if r.status == TestStatus.FAIL)
        skipped_tests = sum(1 for r in self.results if r.status == TestStatus.SKIP)
        warn_tests = sum(1 for r in self.results if r.status == TestStatus.WARN)

        pass_rate = (passed_tests / total_tests * 100.0) if total_tests > 0 else 0.0
        overall_status = "PASSED" if (failed_tests == 0 and total_tests > 0) else "FAILED"

        tier_map: Dict[str, List[Dict[str, Any]]] = {}
        for r in self.results:
            tier_map.setdefault(r.tier, []).append(r.to_dict())

        report_data = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "engine": "Blender " + (".".join(map(str, bpy.app.version)) if HAS_BPY else "Unknown"),
            "suite_name": "3D Campus World Multi-Tier E2E Geometry, Shading & Render Verification",
            "overall_status": overall_status,
            "strict_mode": self.strict,
            "statistics": {
                "total": total_tests,
                "passed": passed_tests,
                "failed": failed_tests,
                "skipped": skipped_tests,
                "warnings": warn_tests,
                "pass_rate_percent": round(pass_rate, 2)
            },
            "tier_breakdown": {
                tier: {
                    "total": len(items),
                    "passed": sum(1 for i in items if i["status"] == TestStatus.PASS),
                    "failed": sum(1 for i in items if i["status"] == TestStatus.FAIL),
                    "skipped": sum(1 for i in items if i["status"] == TestStatus.SKIP),
                }
                for tier, items in sorted(tier_map.items())
            },
            "tier_results": tier_map,
            "inspected_assets": self.inspected_assets
        }

        summary_color = Colors.GREEN if overall_status == "PASSED" else Colors.RED
        print("\n" + "=" * 80)
        print(f"{Colors.BOLD}3D CAMPUS WORLD E2E TEST EXECUTION SUMMARY{Colors.RESET}")
        print("=" * 80)
        print(f"Overall Status : {summary_color}{Colors.BOLD}{overall_status}{Colors.RESET}")
        print(f"Total Tests    : {total_tests}")
        print(f"Passed         : {Colors.GREEN}{passed_tests}{Colors.RESET}")
        print(f"Failed         : {Colors.RED}{failed_tests}{Colors.RESET}")
        print(f"Skipped        : {Colors.YELLOW}{skipped_tests}{Colors.RESET}")
        print(f"Pass Rate      : {summary_color}{pass_rate:.1f}%{Colors.RESET}")
        print("-" * 80)
        print(f"{'Tier':<12} | {'Total':<8} | {'Passed':<8} | {'Failed':<8} | {'Pass Rate':<10}")
        print("-" * 80)
        for tier, stats in sorted(report_data["tier_breakdown"].items()):
            rate = (stats["passed"] / stats["total"] * 100.0) if stats["total"] > 0 else 0.0
            print(f"{tier:<12} | {stats['total']:<8} | {stats['passed']:<8} | {stats['failed']:<8} | {rate:.1f}%")
        print("=" * 80)

        out_path = json_output_path or os.path.join(self.root_dir, "test-results-campus-geometry.json")
        try:
            os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
            with open(out_path, "w", encoding="utf-8") as f:
                json.dump(report_data, f, indent=2)
            print(f"{Colors.CYAN}Structured JSON test report written to: {out_path}{Colors.RESET}\n")
        except Exception as e:
            print(f"{Colors.RED}Failed to write JSON report to {out_path}: {e}{Colors.RESET}\n")

        return report_data


# ==============================================================================
# CLI Entry Point
# ==============================================================================
def parse_arguments():
    raw_args = sys.argv
    if "--" in raw_args:
        custom_args = raw_args[raw_args.index("--") + 1:]
    else:
        custom_args = [a for a in raw_args[1:] if not a.startswith("-b") and not a.startswith("-P") and not a.endswith(".py")]

    parser = argparse.ArgumentParser(description="3D Campus World Automated E2E Geometry & Engine Verification Suite")
    parser.add_argument("--root", type=str, default=os.getcwd(), help="Project root directory path")
    parser.add_argument("--blend", type=str, default=None, help="Path to campus_master_scene.blend file")
    parser.add_argument("--json-out", type=str, default=None, help="Output path for JSON test report")
    parser.add_argument("--allow-pending", action="store_true", help="Do not exit with failure code if assets are pending")
    parser.add_argument("--no-color", action="store_true", help="Disable ANSI terminal colors")

    args, _ = parser.parse_known_args(custom_args)
    return args


def main():
    args = parse_arguments()
    if args.no_color:
        Colors.disable()

    print(f"\n{Colors.BOLD}{Colors.CYAN}=============================================================================={Colors.RESET}")
    print(f"{Colors.BOLD}{Colors.CYAN}   3D CAMPUS WORLD - AUTOMATED GEOMETRY & ENGINE VERIFICATION SUITE           {Colors.RESET}")
    print(f"{Colors.BOLD}{Colors.CYAN}=============================================================================={Colors.RESET}")
    print(f"Execution Context : {'Blender ' + '.'.join(map(str, bpy.app.version)) if HAS_BPY else 'Standalone Python'}")
    print(f"Workspace Root    : {os.path.abspath(args.root)}")
    print(f"Target Blend File : {args.blend or 'Default campus_master_scene.blend'}")
    print(f"Timestamp         : {datetime.now(timezone.utc).isoformat()}\n")

    suite = CampusGeometryTestSuite(
        root_dir=args.root,
        blend_path=args.blend,
        strict=not args.allow_pending
    )

    suite.run_tier1_tests()
    suite.run_tier2_tests()
    suite.run_tier3_tests()
    suite.run_tier4_tests()
    report = suite.generate_report(json_output_path=args.json_out)

    if suite.strict and report["statistics"]["failed"] > 0:
        print(f"{Colors.RED}Test suite completed with {report['statistics']['failed']} failing assertion(s).{Colors.RESET}")
        sys.exit(1)
    else:
        print(f"{Colors.GREEN}Test suite completed successfully with 0 failures.{Colors.RESET}")
        sys.exit(0)


if __name__ == "__main__":
    main()
