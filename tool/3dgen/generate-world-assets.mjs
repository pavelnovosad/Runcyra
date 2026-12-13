import fs from 'node:fs/promises';
import path from 'node:path';

import * as THREE from 'three';
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js';

if (typeof globalThis.FileReader === 'undefined') {
  class NodeFileReader {
    constructor() {
      this.result = null;
      this.error = null;
      this.onload = null;
      this.onerror = null;
      this.onloadend = null;
    }

    async readAsArrayBuffer(blob) {
      try {
        this.result = await blob.arrayBuffer();
        this.onload?.({ target: this });
        this.onloadend?.({ target: this });
      } catch (error) {
        this.error = error;
        this.onerror?.({ target: this, error });
        this.onloadend?.({ target: this });
      }
    }

    async readAsText(blob) {
      try {
        this.result = await blob.text();
        this.onload?.({ target: this });
        this.onloadend?.({ target: this });
      } catch (error) {
        this.error = error;
        this.onerror?.({ target: this, error });
        this.onloadend?.({ target: this });
      }
    }
  }

  globalThis.FileReader = NodeFileReader;
}

const ROOT = '/Users/pavelnovosad/Desktop/Test/assets/models';
const HDR = 'https://modelviewer.dev/shared-assets/environments/spruit_sunrise_1k_HDR.hdr';

const exporter = new GLTFExporter();

function makeMaterial(color, roughness = 0.8, metalness = 0.02, vertexColors = false) {
  return new THREE.MeshStandardMaterial({
    color,
    roughness,
    metalness,
    vertexColors,
  });
}

function addMesh(scene, geometry, material, x, y, z, rx = 0, ry = 0, rz = 0) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.position.set(x, y, z);
  mesh.rotation.set(rx, ry, rz);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  scene.add(mesh);
  return mesh;
}

function addGroup(scene, x, y, z) {
  const group = new THREE.Group();
  group.position.set(x, y, z);
  scene.add(group);
  return group;
}

function addTree(scene, x, z, scale = 1) {
  const group = addGroup(scene, x, 0, z);
  const trunk = new THREE.Mesh(
    new THREE.CylinderGeometry(0.18 * scale, 0.22 * scale, 2.0 * scale, 8),
    makeMaterial(0x6b4b2a, 0.9, 0.0),
  );
  trunk.position.y = 1.0 * scale;
  group.add(trunk);

  const canopy = new THREE.Mesh(
    new THREE.SphereGeometry(1.0 * scale, 14, 12),
    makeMaterial(0x2d7a39, 0.95, 0.01),
  );
  canopy.position.y = 2.45 * scale;
  canopy.scale.set(1.0, 0.9, 1.0);
  group.add(canopy);

  const canopy2 = new THREE.Mesh(
    new THREE.SphereGeometry(0.78 * scale, 12, 10),
    makeMaterial(0x1f5d2d, 0.98, 0.01),
  );
  canopy2.position.set(0.55 * scale, 2.1 * scale, -0.15 * scale);
  group.add(canopy2);
}

function addLamp(scene, x, z, scale = 1) {
  const group = addGroup(scene, x, 0, z);
  const pole = new THREE.Mesh(
    new THREE.CylinderGeometry(0.08 * scale, 0.11 * scale, 3.2 * scale, 10),
    makeMaterial(0x8795a6, 0.45, 0.2),
  );
  pole.position.y = 1.6 * scale;
  group.add(pole);

  const arm = new THREE.Mesh(
    new THREE.BoxGeometry(0.9 * scale, 0.08 * scale, 0.08 * scale),
    makeMaterial(0xa5b0bc, 0.48, 0.2),
  );
  arm.position.set(0.32 * scale, 3.08 * scale, 0);
  arm.rotation.z = -0.38;
  group.add(arm);

  const bulb = new THREE.Mesh(
    new THREE.SphereGeometry(0.12 * scale, 10, 8),
    makeMaterial(0xfff1c1, 0.12, 0.0),
  );
  bulb.position.set(0.72 * scale, 2.85 * scale, 0);
  group.add(bulb);
}

function addBuilding(scene, opts) {
  const {
    x,
    z,
    w,
    d,
    h,
    bodyColor,
    accentColor,
    roofColor,
    windowsColor,
    doorColor,
    roofStyle = 'flat',
  } = opts;

  const group = addGroup(scene, x, 0, z);

  const base = new THREE.Mesh(
    new THREE.BoxGeometry(w, h, d),
    makeMaterial(bodyColor, 0.82, 0.02),
  );
  base.position.y = h / 2;
  group.add(base);

  const inset = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.86, h * 0.78, d * 0.86),
    makeMaterial(accentColor, 0.72, 0.02),
  );
  inset.position.set(0, h * 0.51, 0);
  group.add(inset);

  const door = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.18, h * 0.40, d * 0.04),
    makeMaterial(doorColor, 0.52, 0.02),
  );
  door.position.set(0, h * 0.20, d / 2 + 0.04);
  group.add(door);

  const stripCount = Math.max(3, Math.floor(h / 1.4));
  for (let i = 0; i < stripCount; i++) {
    const strip = new THREE.Mesh(
      new THREE.BoxGeometry(w * 0.72, 0.06, d * 0.04),
      makeMaterial(windowsColor, 0.15, 0.0),
    );
    strip.position.set(0, h * 0.25 + i * (h * 0.13), d / 2 + 0.03);
    group.add(strip);
  }

  const sideBand = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.08, h * 0.68, d * 0.92),
    makeMaterial(roofColor, 0.36, 0.02),
  );
  sideBand.position.set(-w * 0.46, h * 0.54, 0);
  group.add(sideBand);

  const sideBand2 = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.08, h * 0.68, d * 0.92),
    makeMaterial(roofColor, 0.36, 0.02),
  );
  sideBand2.position.set(w * 0.46, h * 0.54, 0);
  group.add(sideBand2);

  if (roofStyle === 'flat') {
    const roof = new THREE.Mesh(
      new THREE.BoxGeometry(w * 1.02, h * 0.10, d * 1.02),
      makeMaterial(roofColor, 0.86, 0.02),
    );
    roof.position.y = h + h * 0.05;
    group.add(roof);
    const parapet = new THREE.Mesh(
      new THREE.BoxGeometry(w * 1.06, h * 0.03, d * 1.06),
      makeMaterial(accentColor, 0.75, 0.02),
    );
    parapet.position.y = h + h * 0.12;
    group.add(parapet);
  } else if (roofStyle === 'dome') {
    const dome = new THREE.Mesh(
      new THREE.SphereGeometry(Math.max(w, d) * 0.34, 24, 18),
      makeMaterial(roofColor, 0.68, 0.02),
    );
    dome.scale.set(1.0, 0.6, 1.0);
    dome.position.y = h + 0.12;
    group.add(dome);
  } else if (roofStyle === 'stadium') {
    const ring = new THREE.Mesh(
      new THREE.TorusGeometry(
        Math.max(w, d) * 0.54,
        Math.max(w, d) * 0.14,
        10,
        36,
      ),
      makeMaterial(roofColor, 0.84, 0.01),
    );
    ring.rotation.x = Math.PI / 2;
    ring.scale.set(1.3, 0.52, 1.0);
    ring.position.y = h + 0.25;
    group.add(ring);
  }

  const steps = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.96, h * 0.10, d * 0.18),
    makeMaterial(0xdfe5ef, 0.84, 0.02),
  );
  steps.position.set(0, 0.18, d / 2 + 0.06);
  group.add(steps);
}

function addRoad(scene, x, z, w, d, y = 0.03, color = 0x232a34) {
  addMesh(
    scene,
    new THREE.BoxGeometry(w, 0.06, d),
    makeMaterial(color, 0.95, 0.0),
    x,
    y,
    z,
  );
}

function addWindowsGrid(scene, x, y, z, w, h, count, color = 0xcfe8ff) {
  for (let i = 0; i < count; i++) {
    const row = Math.floor(i / 2);
    const col = i % 2;
    addMesh(
      scene,
      new THREE.BoxGeometry(w, 0.08, h),
      makeMaterial(color, 0.12, 0.0),
      x + (col * w * 1.5),
      y + row * (h * 1.6),
      z,
    );
  }
}

function addFacadeRibs(scene, x, z, w, h, ribs, color = 0xdfe8f2, depth = 0.12) {
  for (let i = 0; i < ribs; i++) {
    const t = ribs === 1 ? 0.5 : i / (ribs - 1);
    addMesh(
      scene,
      new THREE.BoxGeometry(depth, h, w * 0.92),
      makeMaterial(color, 0.56, 0.04),
      x,
      h / 2,
      z - (w * 0.46) + t * (w * 0.92),
    );
  }
}

function addRoofUnits(scene, x, y, z, count, spanX, spanZ, color = 0x5f6a7a) {
  for (let i = 0; i < count; i++) {
    const t = count === 1 ? 0.5 : i / (count - 1);
    const dx = (t - 0.5) * spanX;
    const dz = Math.sin(t * Math.PI * 2) * spanZ * 0.32;
    addMesh(
      scene,
      new THREE.BoxGeometry(1.1 + (i % 2) * 0.3, 0.55, 1.6 + (i % 3) * 0.4),
      makeMaterial(color, 0.62, 0.08),
      x + dx,
      y,
      z + dz,
    );
  }
}

function addSteps(scene, x, y, z, w, d, h, count, color = 0xcfd6df) {
  for (let i = 0; i < count; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(w - i * 0.8, h / count, d - i * 0.18),
      makeMaterial(color, 0.82, 0.02),
      x,
      y + (h / count) * i,
      z + i * 0.04,
    );
  }
}

function addFence(scene, x, z, w, d, height = 1.6, color = 0x9ca6b0) {
  addMesh(
    scene,
    new THREE.BoxGeometry(w, height, d),
    makeMaterial(color, 0.55, 0.04),
    x,
    height / 2,
    z,
  );
}

function addLightCluster(scene, x, z, count = 4) {
  for (let i = 0; i < count; i++) {
    addLamp(scene, x + i * 2.2, z, 0.82);
  }
}

function addRockCluster(scene, x, z, scale = 1) {
  const rocks = [
    [0, 0, 1.0, 1.2, 0.8],
    [1.2, 0.2, 0.7, 0.8, 1.0],
    [-1.0, -0.1, 0.9, 0.7, 0.9],
  ];
  for (const [dx, dy, dz, sx, sz] of rocks) {
    addMesh(
      scene,
      new THREE.IcosahedronGeometry(0.9 * scale, 0),
      makeMaterial(0x74797f, 0.88, 0.0),
      x + dx * scale,
      0.5 + dy * scale,
      z + dz * scale,
      0.2 * scale,
      0.3 * scale,
      0.1 * scale,
    );
  }
}

function addTrack(scene, x, z, w, d, h = 0.18) {
  const group = addGroup(scene, x, 0, z);
  const outer = new THREE.Mesh(
    new THREE.BoxGeometry(w, h, d),
    makeMaterial(0x6b2334, 0.92, 0.0),
  );
  outer.position.y = h / 2;
  group.add(outer);

  const field = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.58, 0.09, d * 0.44),
    makeMaterial(0x204f32, 0.95, 0.0),
  );
  field.position.y = h + 0.02;
  group.add(field);

  const infield = new THREE.Mesh(
    new THREE.BoxGeometry(w * 0.34, 0.08, d * 0.20),
    makeMaterial(0x7d5527, 0.9, 0.0),
  );
  infield.position.y = h + 0.06;
  group.add(infield);
}

function stadiumPathPoints(length, width, segments = 32) {
  const straight = (length - width) / 2;
  const radius = width / 2;
  const points = [];

  for (let i = 0; i <= segments; i++) {
    const t = i / segments;
    points.push(
      new THREE.Vector3(-straight + t * (2 * straight), 0, -radius),
    );
  }
  for (let i = 1; i <= segments; i++) {
    const t = i / segments;
    const angle = -Math.PI / 2 + (Math.PI * t);
    points.push(
      new THREE.Vector3(
        straight + Math.cos(angle) * radius,
        0,
        Math.sin(angle) * radius,
      ),
    );
  }
  for (let i = 1; i <= segments; i++) {
    const t = i / segments;
    points.push(
      new THREE.Vector3(straight - t * (2 * straight), 0, radius),
    );
  }
  for (let i = 1; i < segments; i++) {
    const t = i / segments;
    const angle = Math.PI / 2 + (Math.PI * t);
    points.push(
      new THREE.Vector3(
        -straight + Math.cos(angle) * radius,
        0,
        Math.sin(angle) * radius,
      ),
    );
  }

  return points;
}

function stadiumShape(length, width) {
  const shape = new THREE.Shape();
  const straight = (length - width) / 2;
  const radius = width / 2;
  shape.moveTo(-straight, -radius);
  shape.lineTo(straight, -radius);
  shape.absarc(straight, 0, radius, -Math.PI / 2, Math.PI / 2, false);
  shape.lineTo(-straight, radius);
  shape.absarc(-straight, 0, radius, Math.PI / 2, -Math.PI / 2, false);
  return shape;
}

function addLineLoop(scene, points, color, opacity = 1, y = 0.15) {
  const curvePoints = points.map(
    (point) => new THREE.Vector3(point.x, point.y + y, point.z),
  );
  curvePoints.push(curvePoints[0].clone());
  const curve = new THREE.CatmullRomCurve3(curvePoints, true, 'catmullrom', 0.05);
  const geometry = new THREE.TubeGeometry(curve, 240, 0.08, 6, true);
  const material = makeMaterial(color, 0.10, 0.0);
  material.transparent = opacity < 1;
  material.opacity = opacity;
  const mesh = new THREE.Mesh(geometry, material);
  scene.add(mesh);
  return mesh;
}

async function exportScene(scene, fileName) {
  const result = await new Promise((resolve, reject) => {
    exporter.parse(
      scene,
      resolve,
      reject,
      {
        binary: true,
        trs: true,
        onlyVisible: true,
        maxTextureSize: 2048,
      },
    );
  });

  await fs.writeFile(path.join(ROOT, fileName), Buffer.from(result));
}

function makeTerrainScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x87c8ff);
  scene.fog = new THREE.Fog(0x87c8ff, 70, 220);

  const plane = new THREE.PlaneGeometry(180, 180, 160, 160);
  const positions = plane.attributes.position;
  const colors = [];
  const color = new THREE.Color();

  for (let i = 0; i < positions.count; i++) {
    const x = positions.getX(i);
    const z = positions.getY(i);
    const radial = Math.sqrt((x + 25) ** 2 + (z + 18) ** 2);
    const valley = Math.exp(-((x - 2) ** 2 + (z + 8) ** 2) / 220);
    const hill = Math.exp(-((x - 30) ** 2 + (z - 20) ** 2) / 260);
    const coast = Math.exp(-((x + 64) ** 2 + (z + 50) ** 2) / 250);
    const height =
      Math.sin(x * 0.10) * 0.15 +
      Math.cos(z * 0.12) * 0.14 +
      hill * 2.2 -
      radial * 0.004 -
      coast * 2.8 +
      valley * 1.2;
    positions.setZ(i, height);

    const tint = 0.48 + Math.min(0.22, height * 0.05);
    color.setHSL(0.32, 0.40 + (height > 0 ? 0.08 : 0), tint);
    colors.push(color.r, color.g, color.b);
  }
  plane.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  plane.computeVertexNormals();

  const ground = new THREE.Mesh(
    plane,
    makeMaterial(0x2f7b41, 0.98, 0.0, true),
  );
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  const water = new THREE.Mesh(
    new THREE.PlaneGeometry(90, 90),
    makeMaterial(0x0d5f8a, 0.72, 0.0),
  );
  water.rotation.x = -Math.PI / 2;
  water.position.set(-60, 0.02, -58);
  scene.add(water);

  const water2 = new THREE.Mesh(
    new THREE.PlaneGeometry(70, 35),
    makeMaterial(0x0b4d72, 0.76, 0.0),
  );
  water2.rotation.x = -Math.PI / 2;
  water2.position.set(-65, 0.02, 52);
  scene.add(water2);

  for (let i = 0; i < 22; i++) {
    const x = -58 + Math.cos(i * 0.28) * 8;
    const z = -58 + Math.sin(i * 0.28) * 8;
    addMesh(
      scene,
      new THREE.CylinderGeometry(0.12, 0.14, 0.12, 8),
      makeMaterial(0xf2e6bb, 0.8, 0.0),
      x,
      0.08,
      z,
    );
  }

  const shoreline = new THREE.Mesh(
    new THREE.CylinderGeometry(38, 42, 1.2, 32, 1, false, 180, Math.PI),
    makeMaterial(0xb79f7c, 0.92, 0.0),
  );
  shoreline.rotation.z = Math.PI / 2;
  shoreline.position.set(-60, 0.4, -58);
  scene.add(shoreline);

  addRoad(scene, 8, 10, 120, 6, 0.03, 0x232a34);
  addRoad(scene, -14, 0, 6, 96, 0.03, 0x232a34);
  addRoad(scene, 16, -8, 92, 5, 0.03, 0x2a2f3c);
  addRoad(scene, 34, 18, 10, 70, 0.025, 0x262d39);
  addRoad(scene, -12, 14, 44, 4, 0.035, 0xa38f79);
  addRoad(scene, 4, -22, 42, 4, 0.035, 0xb8a183);
  addRoad(scene, 14, 30, 52, 4, 0.035, 0xb1a08a);

  const treePositions = [
    [-52, -28], [-48, -18], [-42, -10], [-35, -25], [-30, -18], [-24, -28],
    [-55, 8], [-47, 14], [-40, 20], [-33, 16], [-25, 11], [-17, 18],
    [-56, 36], [-47, 33], [-39, 39], [-31, 34], [-22, 41], [-10, 34],
    [18, 42], [25, 36], [32, 42], [40, 35], [49, 28], [56, 20],
    [52, -28], [45, -20], [40, -10], [33, -18], [24, -24], [18, -33],
  ];
  treePositions.forEach(([x, z], index) => {
    addTree(scene, x, z, 1 + ((index % 3) * 0.16));
    if (index % 2 === 0) {
      addTree(scene, x + 2.4, z + 1.8, 0.86 + ((index % 4) * 0.08));
    }
  });

  addRockCluster(scene, 56, -44, 1.0);
  addRockCluster(scene, 60, 44, 0.9);
  addRockCluster(scene, -62, 48, 1.1);
  addRockCluster(scene, -58, -46, 1.0);
  addRockCluster(scene, -28, -48, 0.55);
  addRockCluster(scene, 8, 52, 0.7);
  addRockCluster(scene, 42, 48, 0.6);

  for (let i = -5; i <= 6; i++) {
    addLamp(scene, i * 9, 16, 1.0);
    addLamp(scene, i * 9, -16, 1.0);
  }
  for (let i = -3; i <= 4; i++) {
    addLamp(scene, -18, i * 8, 0.92);
    addLamp(scene, 36, i * 8, 0.92);
  }

  for (let i = 0; i < 10; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(5 + (i % 2), 6 + (i % 3), 4 + (i % 2)),
      makeMaterial(0x6d7278, 0.9, 0.0),
      58 + (i % 3) * 3,
      1.5 + (i % 3),
      -50 + i * 9,
      0,
      (i % 5) * 0.15,
      0,
    );
  }

  for (let i = 0; i < 18; i++) {
    const x = -28 + i * 3.0;
    addMesh(
      scene,
      new THREE.BoxGeometry(0.35, 0.06, 3.2),
      makeMaterial(0xeae3d4, 0.86, 0.02),
      x,
      0.06,
      12.5 + (i % 2) * 0.3,
    );
  }

  for (let i = 0; i < 8; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(16, 0.18, 2.4),
      makeMaterial(0xd8d2c8, 0.82, 0.02),
      -10 + i * 6.2,
      0.12,
      12 + (i % 2) * 2.2,
    );
  }

  for (let i = 0; i < 7; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(8, 0.12, 1.4),
      makeMaterial(0xe9e3d8, 0.72, 0.02),
      10 + i * 5.8,
      0.10,
      -18 + (i % 2) * 1.8,
    );
  }

  for (let i = 0; i < 12; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(2.2, 0.12, 2.2),
      makeMaterial(0xd8d3ca, 0.86, 0.02),
      -18 + (i % 4) * 7.0,
      0.08,
      24 + Math.floor(i / 4) * 4.4,
    );
  }

  addRockCluster(scene, -50, 20, 0.7);
  addRockCluster(scene, 48, -18, 0.6);
  addRockCluster(scene, 24, 46, 0.5);
  addRockCluster(scene, -12, -46, 0.45);

  return scene;
}

function makeStadiumScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x08111d);
  scene.fog = new THREE.Fog(0x08111d, 85, 320);

  const ground = new THREE.Mesh(
    new THREE.CircleGeometry(150, 96),
    makeMaterial(0x15222e, 0.98, 0.0),
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = -0.01;
  scene.add(ground);

  const outerLength = 176.91;
  const outerWidth = 92.5;
  const innerLength = 84.39;
  const innerWidth = 73.0;
  const trackHeight = 0.28;
  const outerStraight = (outerLength - outerWidth) / 2;
  const outerRadius = outerWidth / 2;
  const trackShape = stadiumShape(outerLength, outerWidth);
  trackShape.holes.push(stadiumShape(innerLength, innerWidth));

  const trackMesh = new THREE.Mesh(
    new THREE.ExtrudeGeometry(trackShape, {
      depth: trackHeight,
      bevelEnabled: false,
      curveSegments: 48,
      steps: 1,
    }),
    makeMaterial(0x7b2433, 0.94, 0.0),
  );
  trackMesh.rotation.x = -Math.PI / 2;
  trackMesh.position.y = 0.08;
  scene.add(trackMesh);

  const infield = new THREE.Mesh(
    new THREE.ShapeGeometry(stadiumShape(innerLength, innerWidth)),
    makeMaterial(0x2f6a39, 0.96, 0.0),
  );
  infield.rotation.x = -Math.PI / 2;
  infield.position.y = 0.10;
  scene.add(infield);

  const laneWidths = 1.22;
  for (let lane = 0; lane <= 8; lane++) {
    const laneLength = outerLength - lane * laneWidths * 2;
    const laneWidth = outerWidth - lane * laneWidths * 2;
    if (laneLength <= innerLength || laneWidth <= innerWidth) {
      continue;
    }
    addLineLoop(
      scene,
      stadiumPathPoints(laneLength, laneWidth, 34),
      0xffffff,
      lane === 0 ? 0.82 : 0.50,
      0.32 + lane * 0.01,
    );
  }

  // Finish line and starting blocks.
  addMesh(
    scene,
    new THREE.BoxGeometry(2.5, 0.02, outerWidth - 16),
    makeMaterial(0xf4f7ff, 0.2, 0.0),
    outerStraight - 2.5,
    0.34,
    0,
  );
  for (let i = 0; i < 8; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(0.28, 0.12, 0.65),
      makeMaterial(0x111820, 0.92, 0.0),
      -outerStraight + 3.2,
      0.16,
      -15 + i * 0.5,
      0,
      0,
      -0.1,
    );
  }

  for (let i = 0; i < 8; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(0.6, 0.04, 8.4),
      makeMaterial(0xf7f7f7, 0.1, 0.0),
      -outerStraight + 10 + i * 12,
      0.345,
      -16.1,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(0.6, 0.04, 8.4),
      makeMaterial(0xf7f7f7, 0.1, 0.0),
      -outerStraight + 10 + i * 12,
      0.345,
      16.1,
    );
  }

  const seatRings = [
    { major: 96, minor: 54, y: 3.0, color: 0x8d1e2d },
    { major: 102, minor: 60, y: 4.8, color: 0xa22334 },
    { major: 109, minor: 66, y: 6.6, color: 0xb12837 },
    { major: 116, minor: 71, y: 8.4, color: 0xc1313d },
  ];
  for (const ring of seatRings) {
    const seat = new THREE.Mesh(
      new THREE.TorusGeometry(1, 0.6, 10, 88),
      makeMaterial(ring.color, 0.88, 0.0),
    );
    seat.scale.set(ring.major, 1, ring.minor);
    seat.rotation.x = Math.PI / 2;
    seat.position.y = ring.y;
    scene.add(seat);
  }

  for (let sector = 0; sector < 16; sector++) {
    const angle = (sector / 16) * Math.PI * 2;
    const x = Math.cos(angle) * 68;
    const z = Math.sin(angle) * 42;
    addMesh(
      scene,
      new THREE.BoxGeometry(1.2, 6.4, 0.18),
      makeMaterial(sector % 2 === 0 ? 0xf1f4f7 : 0xc6ccd2, 0.82, 0.02),
      x,
      5.2,
      z,
      0,
      angle,
      0.03 * Math.sin(angle * 4),
    );
  }

  for (let i = 0; i < 14; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(1.8, 0.18, 20.0),
      makeMaterial(0x6a1b29, 0.9, 0.0),
      0,
      2.0 + i * 0.6,
      -26 + i * 0.35,
    );
  }

  for (let i = 0; i < 14; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(1.8, 0.18, 20.0),
      makeMaterial(0x6a1b29, 0.9, 0.0),
      0,
      2.0 + i * 0.6,
      26 - i * 0.35,
    );
  }

  for (let lane = 0; lane < 12; lane++) {
    const hue = lane % 2 === 0 ? 0x8d1e2d : 0xa22334;
    addMesh(
      scene,
      new THREE.BoxGeometry(22 + lane * 1.4, 0.18, 1.2),
      makeMaterial(hue, 0.86, 0.0),
      0,
      2.8 + lane * 0.58,
      -24 + lane * 0.14,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(22 + lane * 1.4, 0.18, 1.2),
      makeMaterial(hue, 0.86, 0.0),
      0,
      2.8 + lane * 0.58,
      24 - lane * 0.14,
    );
  }

  for (let aisle = 0; aisle < 12; aisle++) {
    const width = 0.45 + (aisle % 3) * 0.08;
    addMesh(
      scene,
      new THREE.BoxGeometry(width, 0.12, 24.0),
      makeMaterial(0xe6ebf1, 0.78, 0.02),
      -48 + aisle * 8.8,
      2.2 + aisle * 0.55,
      0,
    );
  }

  for (let row = 0; row < 10; row++) {
    const y = 2.6 + row * 0.72;
    const size = 0.20 + row * 0.03;
    addMesh(
      scene,
      new THREE.BoxGeometry(72 - row * 4.2, size, 2.2),
      makeMaterial(row % 2 === 0 ? 0xb21f35 : 0x9e1c2f, 0.78, 0.02),
      0,
      y,
      -34 + row * 0.38,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(72 - row * 4.2, size, 2.2),
      makeMaterial(row % 2 === 0 ? 0xb21f35 : 0x9e1c2f, 0.78, 0.02),
      0,
      y,
      34 - row * 0.38,
    );
  }

  for (let i = 0; i < 28; i++) {
    const angle = (i / 28) * Math.PI * 2;
    addMesh(
      scene,
      new THREE.SphereGeometry(0.18, 8, 6),
      makeMaterial(i % 2 === 0 ? 0xffe5c6 : 0x10263f, 0.4, 0.0),
      Math.cos(angle) * 54,
      6.2 + (i % 4) * 0.35,
      Math.sin(angle) * 32,
    );
  }

  for (let i = 0; i < 8; i++) {
    const x = -outerStraight + 14 + i * 18;
    addMesh(
      scene,
      new THREE.BoxGeometry(0.4, 0.2, 1.4),
      makeMaterial(0xf7f7f7, 0.1, 0.0),
      x,
      0.40,
      -outerRadius + 8.5,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(0.4, 0.2, 1.4),
      makeMaterial(0xf7f7f7, 0.1, 0.0),
      x,
      0.40,
      outerRadius - 8.5,
    );
  }

  for (let i = 0; i < 10; i++) {
    const x = -outerStraight + 18 + i * 14;
    addMesh(
      scene,
      new THREE.BoxGeometry(1.8, 2.8, 0.8),
      makeMaterial(0x313842, 0.86, 0.04),
      x,
      1.4,
      -outerRadius - 1.5,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(1.8, 2.8, 0.8),
      makeMaterial(0x313842, 0.86, 0.04),
      x,
      1.4,
      outerRadius + 1.5,
    );
  }

  for (let i = 0; i < 18; i++) {
    const angle = (i / 18) * Math.PI * 2;
    addMesh(
      scene,
      new THREE.BoxGeometry(0.9, 2.4, 0.9),
      makeMaterial(0x4b5664, 0.82, 0.06),
      Math.cos(angle) * 101,
      1.2,
      Math.sin(angle) * 64,
      0,
      angle,
      0,
    );
  }

  const outerRings = [
    { major: 126, minor: 76, y: 14.0, color: 0xa7afb7, opacity: 0.94 },
    { major: 132, minor: 80, y: 17.0, color: 0x9098a2, opacity: 0.88 },
  ];
  for (const ring of outerRings) {
    const shell = new THREE.Mesh(
      new THREE.TorusGeometry(1, 0.42, 8, 112),
      makeMaterial(ring.color, 0.58, 0.08),
    );
    shell.scale.set(ring.major, 1, ring.minor);
    shell.rotation.x = Math.PI / 2;
    shell.position.y = ring.y;
    scene.add(shell);
  }

  const supportCount = 24;
  const supportTop = 24.5;
  const supportRadiusX = 131.0;
  const supportRadiusZ = 80.0;
  const supportMaterial = makeMaterial(0xb6bcc5, 0.42, 0.20);
  const beamMaterial = makeMaterial(0x8e96a0, 0.50, 0.18);
  const supports = [];

  for (let i = 0; i < supportCount; i++) {
    const t = (i / supportCount) * Math.PI * 2;
    const x = Math.cos(t) * supportRadiusX;
    const z = Math.sin(t) * supportRadiusZ;
    supports.push(new THREE.Vector3(x, 0, z));

    const column = new THREE.Mesh(
      new THREE.CylinderGeometry(0.75, 1.15, supportTop, 10),
      supportMaterial,
    );
    column.position.set(x, supportTop / 2, z);
    column.rotation.z = Math.sin(t * 2.0) * 0.03;
    column.rotation.x = Math.cos(t) * 0.05;
    scene.add(column);
  }

  for (let i = 0; i < supportCount; i++) {
    const a = supports[i];
    const b = supports[(i + 1) % supportCount];
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const len = Math.sqrt((dx * dx) + (dz * dz));
    const angle = Math.atan2(dz, dx);
    const beam = new THREE.Mesh(
      new THREE.BoxGeometry(len, 1.15, 1.15),
      beamMaterial,
    );
    beam.position.set(
      (a.x + b.x) / 2,
      supportTop - 0.5,
      (a.z + b.z) / 2,
    );
    beam.rotation.y = angle;
    beam.rotation.z = Math.sin(angle * 3.0) * 0.14;
    scene.add(beam);

    const upperBeam = new THREE.Mesh(
      new THREE.BoxGeometry(len * 0.94, 0.72, 0.72),
      makeMaterial(0x6f7882, 0.52, 0.18),
    );
    upperBeam.position.set(
      (a.x + b.x) / 2,
      supportTop + 2.8,
      (a.z + b.z) / 2,
    );
    upperBeam.rotation.y = angle;
    upperBeam.rotation.z = Math.sin(angle * 2.0) * 0.12;
    scene.add(upperBeam);
  }

  for (let i = 0; i < supportCount; i++) {
    const a = supports[i];
    const next = supports[(i + 3) % supportCount];
    const dx = next.x - a.x;
    const dz = next.z - a.z;
    const len = Math.sqrt((dx * dx) + (dz * dz));
    const angle = Math.atan2(dz, dx);
    const diagonal = new THREE.Mesh(
      new THREE.BoxGeometry(len, 0.55, 0.55),
      makeMaterial(0x9ca3ad, 0.54, 0.18),
    );
    diagonal.position.set(
      (a.x + next.x) / 2,
      15.0 + (i % 4) * 0.7,
      (a.z + next.z) / 2,
    );
    diagonal.rotation.y = angle;
    diagonal.rotation.z = (i % 2 === 0 ? 1 : -1) * 0.38;
    scene.add(diagonal);
  }

  for (let i = 0; i < 16; i++) {
    const angle = (i / 16) * Math.PI * 2;
    const x = Math.cos(angle) * 110;
    const z = Math.sin(angle) * 68;
    addMesh(
      scene,
      new THREE.BoxGeometry(3.6, 0.22, 0.22),
      makeMaterial(0xf0f4f7, 0.78, 0.02),
      x,
      18.6,
      z,
      0,
      angle,
      0,
    );
  }

  for (let i = 0; i < 16; i++) {
    const angle = (i / 16) * Math.PI * 2;
    addMesh(
      scene,
      new THREE.BoxGeometry(2.8, 0.16, 0.4),
      makeMaterial(0xd9e0e8, 0.82, 0.02),
      Math.cos(angle) * 122,
      13.0,
      Math.sin(angle) * 76,
      0,
      angle,
      0,
    );
  }

  const membrane = new THREE.Mesh(
    new THREE.TorusGeometry(1, 0.20, 8, 112),
    makeMaterial(0xd7dee8, 0.18, 0.0),
  );
  membrane.scale.set(140, 1, 86);
  membrane.rotation.x = Math.PI / 2;
  membrane.position.y = 28.8;
  membrane.material.transparent = true;
  membrane.material.opacity = 0.14;
  scene.add(membrane);

  const scoreboard = new THREE.Mesh(
    new THREE.BoxGeometry(18, 8, 1.4),
    makeMaterial(0x101420, 0.86, 0.02),
  );
  scoreboard.position.set(0, 13, -57);
  scene.add(scoreboard);

  const scoreboardTop = new THREE.Mesh(
    new THREE.BoxGeometry(18.5, 1.0, 1.8),
    makeMaterial(0x5d6675, 0.58, 0.04),
  );
  scoreboardTop.position.set(0, 17.3, -57);
  scene.add(scoreboardTop);

  for (let i = 0; i < 12; i++) {
    addMesh(
      scene,
      new THREE.CylinderGeometry(0.32, 0.32, 20 + (i % 3) * 2, 8),
      makeMaterial(0xb0b6be, 0.5, 0.2),
      -90 + i * 16,
      10.0,
      58,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(1.0, 8.0, 1.0),
      makeMaterial(0xf8fbff, 0.20, 0.0),
      -90 + i * 16,
      24.0,
      58,
    );
  }

  for (let i = 0; i < 24; i++) {
    const angle = (i / 24) * Math.PI * 2;
    addMesh(
      scene,
      new THREE.CylinderGeometry(0.18, 0.24, 12 + (i % 4) * 1.2, 6),
      makeMaterial(0xd9dde3, 0.56, 0.16),
      Math.cos(angle) * 146,
      6.5,
      Math.sin(angle) * 92,
      0,
      0,
      angle * 0.18,
    );
  }

  addLightCluster(scene, -72, -48, 5);
  addLightCluster(scene, 72, -48, 5);
  addLightCluster(scene, -72, 48, 5);
  addLightCluster(scene, 72, 48, 5);

  // Entry tunnels / concourses.
  for (let i = -2; i <= 2; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(12, 8, 8),
      makeMaterial(0x1b2028, 0.9, 0.02),
      i * 36,
      4.0,
      -outerRadius - 8,
    );
    addMesh(
      scene,
      new THREE.BoxGeometry(10, 6, 7),
      makeMaterial(0x212831, 0.88, 0.02),
      i * 34,
      3.0,
      outerRadius + 8,
    );
  }

  addFence(scene, 0, 0, 10, outerWidth * 0.82, 1.3, 0x6c7580);
  addFence(scene, 0, 0, outerLength * 0.82, 0.8, 1.3, 0x6c7580);

  addFence(scene, 0, -outerRadius - 15, 164, 1.2, 1.6, 0x7f8995);
  addFence(scene, 0, outerRadius + 15, 164, 1.2, 1.6, 0x7f8995);

  for (let i = 0; i < 8; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(2.6, 2.4, 0.6),
      makeMaterial(0x1b2028, 0.92, 0.02),
      -58 + i * 16.5,
      1.4,
      -outerRadius - 3.5,
    );
  }

  for (let i = 0; i < 6; i++) {
    addMesh(
      scene,
      new THREE.BoxGeometry(4.0, 1.0, 1.2),
      makeMaterial(0x202833, 0.92, 0.02),
      -54 + i * 22,
      0.6,
      -outerRadius - 6.8,
    );
  }
  return scene;
}

function makeLabScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x081322);
  addRoad(scene, 0, 0, 32, 24, 0.0, 0x101b2d);
  addRoad(scene, 0, -9, 26, 3, 0.04, 0x243044);
  addRoad(scene, -7.5, 5.8, 4.5, 12, 0.03, 0x1a2232);
  addBuilding(scene, {
    x: 0,
    z: 0,
    w: 16,
    d: 12,
    h: 6.2,
    bodyColor: 0x35589a,
    accentColor: 0x1d365f,
    roofColor: 0x74d9ff,
    windowsColor: 0xbff5ff,
    doorColor: 0x0e1830,
  });
  addMesh(
    scene,
    new THREE.BoxGeometry(3.0, 0.3, 3.0),
    makeMaterial(0x9ad7ff, 0.2, 0.0),
    -5.5,
    0.18,
    4.5,
  );
  addMesh(
    scene,
    new THREE.BoxGeometry(2.8, 0.18, 5.0),
    makeMaterial(0x20324f, 0.9, 0.02),
    6.2,
    0.11,
    -4.2,
  );
  addSteps(scene, 0, 0.0, 7.4, 8.2, 2.2, 1.2, 4, 0xd6dee8);
  addSteps(scene, -7.2, 0.0, 4.2, 4.2, 1.6, 0.8, 3, 0xb9c6d8);
  addBuilding(scene, {
    x: 4.0,
    z: 2.8,
    w: 6.5,
    d: 3.0,
    h: 2.4,
    bodyColor: 0x5fa0d6,
    accentColor: 0x3a6b96,
    roofColor: 0xc9f4ff,
    windowsColor: 0xffffff,
    doorColor: 0x1a2440,
  });
  addBuilding(scene, {
    x: -6.2,
    z: -1.6,
    w: 4.2,
    d: 3.6,
    h: 3.1,
    bodyColor: 0x21406d,
    accentColor: 0x132946,
    roofColor: 0x86d8ff,
    windowsColor: 0xdff8ff,
    doorColor: 0x0d1328,
  });
  addWindowsGrid(scene, -4.8, 1.0, 7.3, 0.5, 0.5, 6, 0xdbf4ff);
  addWindowsGrid(scene, 5.7, 1.3, -6.5, 0.35, 0.45, 4, 0x97e6ff);
  addFacadeRibs(scene, -7.6, -1.5, 4.0, 3.1, 4, 0x91a5bb, 0.08);
  addRoofUnits(scene, 0, 6.6, 0, 4, 9.5, 2.2, 0x55718c);
  addRoofUnits(scene, -5.8, 4.0, -1.5, 2, 4.0, 1.0, 0x334862);
  addLightCluster(scene, -10, -10, 3);
  addLightCluster(scene, 8, 10, 3);
  return scene;
}

function makeMuseumScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x09101a);
  addRoad(scene, 0, 0, 34, 26, 0.0, 0x192131);
  addBuilding(scene, {
    x: 0,
    z: 0,
    w: 18,
    d: 14,
    h: 4.8,
    bodyColor: 0x6c7786,
    accentColor: 0x404957,
    roofColor: 0xb2bdca,
    windowsColor: 0xeef4ff,
    doorColor: 0x222833,
    roofStyle: 'dome',
  });
  addBuilding(scene, {
    x: -7.2,
    z: 0.8,
    w: 4.8,
    d: 3.2,
    h: 2.4,
    bodyColor: 0x8893a1,
    accentColor: 0x54606f,
    roofColor: 0xd6dde4,
    windowsColor: 0xf2f7ff,
    doorColor: 0x252c36,
  });
  addMesh(
    scene,
    new THREE.BoxGeometry(12, 0.24, 2.0),
    makeMaterial(0x8591a0, 0.8, 0.0),
    0,
    0.12,
    9.5,
  );
  addMesh(
    scene,
    new THREE.BoxGeometry(5.5, 0.18, 2.6),
    makeMaterial(0xcfd8e3, 0.74, 0.02),
    -6.6,
    0.11,
    8.8,
  );
  addSteps(scene, 0, 0.0, 8.2, 10.8, 2.4, 1.0, 5, 0xd3d8df);
  addSteps(scene, -7.2, 0.0, 7.0, 4.2, 1.6, 0.7, 3, 0xc2c8d1);
  addWindowsGrid(scene, -5.2, 1.1, -6.7, 0.45, 0.6, 5, 0xe5effa);
  addWindowsGrid(scene, -7.5, 0.9, 5.9, 0.35, 0.42, 4, 0xf6fbff);
  addFacadeRibs(scene, -7.6, 0.9, 4.2, 2.3, 4, 0xe3e8ef, 0.08);
  addFence(scene, 0, -8.8, 22, 0.7, 1.0, 0x8f98a3);
  addFence(scene, 0, 8.8, 22, 0.7, 1.0, 0x74808d);
  addRoofUnits(scene, 0, 5.9, 0, 5, 10.2, 2.8, 0x778392);
  addLightCluster(scene, -10, 10, 3);
  addLightCluster(scene, 10, 10, 3);
  return scene;
}

function makeShopScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x0b0914);
  addRoad(scene, 0, 0, 32, 24, 0.0, 0x1a1324);
  addBuilding(scene, {
    x: 0,
    z: 0,
    w: 15,
    d: 11,
    h: 4.6,
    bodyColor: 0x6a4778,
    accentColor: 0x3f294b,
    roofColor: 0xffd166,
    windowsColor: 0xfff4c2,
    doorColor: 0x2d1636,
  });
  addBuilding(scene, {
    x: 6.0,
    z: -1.4,
    w: 4.2,
    d: 3.0,
    h: 2.8,
    bodyColor: 0x3f2a4c,
    accentColor: 0x201225,
    roofColor: 0xffb84a,
    windowsColor: 0xfff5cf,
    doorColor: 0x160a1d,
  });

  const pedestal = new THREE.Mesh(
    new THREE.CylinderGeometry(1.8, 2.0, 0.55, 18),
    makeMaterial(0x2c203a, 0.88, 0.04),
  );
  pedestal.position.set(0, 0.28, 4.0);
  scene.add(pedestal);

  const mannequin = new THREE.Group();
  mannequin.position.set(0, 0.55, 4.0);
  const torso = new THREE.Mesh(
    new THREE.CylinderGeometry(0.55, 0.68, 2.1, 14),
    makeMaterial(0xdad1cc, 0.55, 0.02),
  );
  torso.position.y = 1.5;
  mannequin.add(torso);
  const chest = new THREE.Mesh(
    new THREE.SphereGeometry(0.62, 16, 12),
    makeMaterial(0x2f7fc0, 0.80, 0.04),
  );
  chest.scale.set(1.0, 0.9, 0.9);
  chest.position.y = 2.25;
  mannequin.add(chest);
  const head = new THREE.Mesh(
    new THREE.SphereGeometry(0.42, 18, 14),
    makeMaterial(0xf1c4a7, 0.65, 0.02),
  );
  head.position.y = 3.35;
  mannequin.add(head);
  const base = new THREE.Mesh(
    new THREE.CylinderGeometry(0.35, 0.42, 0.2, 12),
    makeMaterial(0x202530, 0.85, 0.02),
  );
  base.position.y = 0.1;
  mannequin.add(base);
  scene.add(mannequin);

  addMesh(
    scene,
    new THREE.BoxGeometry(5.5, 0.18, 1.0),
    makeMaterial(0xffd98f, 0.72, 0.0),
    0,
    2.5,
    7.0,
  );
  addMesh(
    scene,
    new THREE.BoxGeometry(7.2, 0.12, 0.8),
    makeMaterial(0xffb84d, 0.72, 0.0),
    0,
    3.4,
    6.7,
  );
  addMesh(
    scene,
    new THREE.BoxGeometry(4.2, 1.6, 0.2),
    makeMaterial(0xefdccc, 0.2, 0.0),
    0,
    1.6,
    7.55,
  );
  addFacadeRibs(scene, -6.8, 0.0, 3.2, 4.2, 4, 0x8c6ea0, 0.08);

  addMesh(
    scene,
    new THREE.BoxGeometry(5.0, 0.2, 2.0),
    makeMaterial(0xf1d7ac, 0.6, 0.0),
    -4.0,
    0.12,
    4.6,
  );
  addMesh(
    scene,
    new THREE.BoxGeometry(3.5, 0.14, 1.4),
    makeMaterial(0x65427b, 0.82, 0.02),
    5.2,
    0.09,
    -5.6,
  );
  addSteps(scene, 4.2, 0.0, -4.0, 6.0, 1.4, 0.9, 4, 0xd3c8dd);
  addWindowsGrid(scene, 4.8, 1.2, -7.0, 0.35, 0.45, 4, 0xfff7dd);
  addWindowsGrid(scene, 6.4, 1.0, 4.6, 0.28, 0.32, 5, 0xffe7a8);
  addRoofUnits(scene, 0.5, 4.9, 0.4, 4, 8.0, 1.4, 0x6e587d);
  addLightCluster(scene, -7, -8, 2);
  addLightCluster(scene, 7, -8, 2);
  return scene;
}

async function main() {
  await fs.mkdir(ROOT, { recursive: true });
  await exportScene(makeTerrainScene(), 'athletics_terrain.glb');
  await exportScene(makeStadiumScene(), 'athletics_stadium.glb');
  await exportScene(makeLabScene(), 'athletics_lab.glb');
  await exportScene(makeMuseumScene(), 'athletics_museum.glb');
  await exportScene(makeShopScene(), 'athletics_shop.glb');
  console.log('Wrote athletics world assets');
}

await main();
