import fs from 'node:fs/promises';
import path from 'node:path';

import * as THREE from 'three';
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js';

const outFile = path.resolve(
  '/Users/pavelnovosad/Desktop/Test/assets/models/athletics_campus.glb',
);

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

function makeMaterial(color, roughness = 0.8, metalness = 0.02) {
  return new THREE.MeshStandardMaterial({
    color,
    roughness,
    metalness,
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
    makeMaterial(0x6b4b2a, 0.85, 0.0),
  );
  trunk.position.y = 1.0 * scale;
  group.add(trunk);

  const canopy = new THREE.Mesh(
    new THREE.SphereGeometry(1.0 * scale, 14, 12),
    makeMaterial(0x2d7a39, 0.92, 0.01),
  );
  canopy.position.y = 2.45 * scale;
  canopy.scale.set(1.0, 0.9, 1.0);
  group.add(canopy);

  const canopy2 = new THREE.Mesh(
    new THREE.SphereGeometry(0.78 * scale, 12, 10),
    makeMaterial(0x1f5d2d, 0.96, 0.01),
  );
  canopy2.position.set(0.55 * scale, 2.1 * scale, -0.15 * scale);
  group.add(canopy2);

  return group;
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

  return group;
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
    makeMaterial(accentColor, 0.70, 0.02),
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

  if (roofStyle === 'flat') {
    const roof = new THREE.Mesh(
      new THREE.BoxGeometry(w * 1.02, h * 0.10, d * 1.02),
      makeMaterial(roofColor, 0.86, 0.02),
    );
    roof.position.y = h + h * 0.05;
    group.add(roof);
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
      new THREE.TorusGeometry(Math.max(w, d) * 0.54, Math.max(w, d) * 0.14, 10, 36),
      makeMaterial(roofColor, 0.84, 0.01),
    );
    ring.rotation.x = Math.PI / 2;
    ring.scale.set(1.3, 0.52, 1.0);
    ring.position.y = h + 0.25;
    group.add(ring);
  }

  return group;
}

function addRoad(scene, x, z, w, d, y = 0.03, color = 0x232a34) {
  return addMesh(
    scene,
    new THREE.BoxGeometry(w, 0.06, d),
    makeMaterial(color, 0.95, 0.0),
    x,
    y,
    z,
  );
}

function addTrack(scene, x, z, w, d, h = 0.12) {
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

  return group;
}

async function main() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x87c8ff);
  scene.fog = new THREE.Fog(0x87c8ff, 70, 210);

  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(180, 180, 120, 120),
    makeMaterial(0x2f7b41, 0.98, 0.0),
  );
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;

  const positions = ground.geometry.attributes.position;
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
  }
  ground.geometry.computeVertexNormals();
  scene.add(ground);

  const water = new THREE.Mesh(
    new THREE.PlaneGeometry(90, 90, 4, 4),
    makeMaterial(0x0d5f8a, 0.72, 0.0),
  );
  water.rotation.x = -Math.PI / 2;
  water.position.set(-60, 0.02, -58);
  scene.add(water);

  const water2 = new THREE.Mesh(
    new THREE.PlaneGeometry(70, 35, 2, 2),
    makeMaterial(0x0b4d72, 0.76, 0.0),
  );
  water2.rotation.x = -Math.PI / 2;
  water2.position.set(-65, 0.02, 52);
  scene.add(water2);

  // Roads and campus loop.
  addRoad(scene, 8, 10, 120, 6);
  addRoad(scene, -14, 0, 6, 96);
  addRoad(scene, 16, -8, 92, 5);
  addRoad(scene, 34, 18, 10, 70, 0.025, 0x262d39);

  // Stadium center.
  addTrack(scene, 10, 6, 32, 22, 0.18);
  addBuilding(scene, {
    x: 10,
    z: 6,
    w: 38,
    d: 28,
    h: 4.2,
    bodyColor: 0xcfcfd2,
    accentColor: 0x8e939a,
    roofColor: 0xe45a5f,
    windowsColor: 0xdde8ff,
    doorColor: 0x2b2f36,
    roofStyle: 'stadium',
  });

  // Lab.
  addBuilding(scene, {
    x: -28,
    z: -8,
    w: 16,
    d: 12,
    h: 6.2,
    bodyColor: 0x35589a,
    accentColor: 0x1d365f,
    roofColor: 0x74d9ff,
    windowsColor: 0xbff5ff,
    doorColor: 0x0e1830,
  });
  addBuilding(scene, {
    x: -24.5,
    z: -5.0,
    w: 6.5,
    d: 3.0,
    h: 2.4,
    bodyColor: 0x5fa0d6,
    accentColor: 0x3a6b96,
    roofColor: 0xc9f4ff,
    windowsColor: 0xffffff,
    doorColor: 0x1a2440,
  });

  // Museum / records hall.
  addBuilding(scene, {
    x: -32,
    z: 24,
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

  // Shop.
  addBuilding(scene, {
    x: 31,
    z: -7,
    w: 15,
    d: 11,
    h: 4.6,
    bodyColor: 0x6a4778,
    accentColor: 0x3f294b,
    roofColor: 0xffd166,
    windowsColor: 0xfff4c2,
    doorColor: 0x2d1636,
  });

  // Walkways / plaza blocks.
  addRoad(scene, -12, 14, 44, 4, 0.035, 0xa38f79);
  addRoad(scene, 4, -22, 42, 4, 0.035, 0xb8a183);
  addRoad(scene, 14, 30, 52, 4, 0.035, 0xb1a08a);

  // Trees belts around the campus.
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

  // Lamp lines.
  for (let i = -5; i <= 6; i++) {
    addLamp(scene, i * 9, 16, 1.0);
    addLamp(scene, i * 9, -16, 1.0);
  }
  for (let i = -3; i <= 4; i++) {
    addLamp(scene, -18, i * 8, 0.92);
    addLamp(scene, 36, i * 8, 0.92);
  }

  // Small entrances and walls to feel like an enclosed athletics campus.
  addBuilding(scene, {
    x: 0,
    z: 46,
    w: 10,
    d: 4,
    h: 2.2,
    bodyColor: 0xc8d1dd,
    accentColor: 0x8d98a8,
    roofColor: 0xf7fbff,
    windowsColor: 0xeaf2ff,
    doorColor: 0x202533,
  });
  addBuilding(scene, {
    x: 0,
    z: -46,
    w: 10,
    d: 4,
    h: 2.2,
    bodyColor: 0xc8d1dd,
    accentColor: 0x8d98a8,
    roofColor: 0xf7fbff,
    windowsColor: 0xeaf2ff,
    doorColor: 0x202533,
  });

  // Rock cliffs on the edges.
  for (let i = 0; i < 12; i++) {
    const x = 58 + (i % 3) * 3;
    const z = -50 + i * 9;
    addMesh(
      scene,
      new THREE.BoxGeometry(5 + (i % 2), 6 + (i % 3), 4 + (i % 2)),
      makeMaterial(0x6d7278, 0.9, 0.0),
      x,
      1.5 + (i % 3),
      z,
      0,
      (i % 5) * 0.15,
      0,
    );
  }

  // Lighting setup is optional for export; keep scene readable for exporter preview.
  const exporter = new GLTFExporter();
  const glb = await new Promise((resolve, reject) => {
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

  await fs.writeFile(outFile, Buffer.from(glb));
  console.log(`Wrote ${outFile}`);
}

await main();
