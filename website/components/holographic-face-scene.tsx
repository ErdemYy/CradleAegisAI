"use client";

import { Points, PointMaterial } from "@react-three/drei";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { useMemo, useRef } from "react";
import * as THREE from "three";

type MeshPayload = {
  particles: Float32Array;
  segments: Float32Array;
};

function createNeonatalMesh(compact: boolean): MeshPayload {
  const rows = compact ? 18 : 28;
  const cols = compact ? 26 : 40;
  const particles: number[] = [];
  const lineSegments: number[] = [];
  const pointRows: THREE.Vector3[][] = [];

  for (let row = 0; row < rows; row += 1) {
    const v = row / (rows - 1);
    const y = -1.22 + v * 2.34;
    const cranialBias = y < -0.12 ? 1.18 : 1 - Math.max(0, y - 0.1) * 0.28;
    const width =
      Math.sqrt(Math.max(0.035, 1 - Math.pow(y * 0.78, 2))) *
      0.84 *
      cranialBias;
    const depth = 0.54 + (1 - v) * 0.17;
    const rowPoints: THREE.Vector3[] = [];

    for (let col = 0; col < cols; col += 1) {
      const s = col / (cols - 1);
      const theta = -Math.PI * 0.78 + s * Math.PI * 1.56;
      const cheek = Math.abs(Math.cos(theta)) * 0.055 * Math.sin(v * Math.PI);
      const x = Math.sin(theta) * width;
      const z = Math.cos(theta) * depth - cheek;
      const point = new THREE.Vector3(x, y, z);
      rowPoints.push(point);
      particles.push(point.x, point.y, point.z);
    }
    pointRows.push(rowPoints);
  }

  for (let row = 0; row < rows; row += 1) {
    for (let col = 0; col < cols; col += 1) {
      const current = pointRows[row][col];
      const right = pointRows[row][col + 1];
      const down = pointRows[row + 1]?.[col];
      const diagonal = pointRows[row + 1]?.[col + 1];

      if (right) {
        lineSegments.push(
          current.x,
          current.y,
          current.z,
          right.x,
          right.y,
          right.z,
        );
      }
      if (down) {
        lineSegments.push(
          current.x,
          current.y,
          current.z,
          down.x,
          down.y,
          down.z,
        );
      }
      if (diagonal && (row + col) % 4 === 0) {
        lineSegments.push(
          current.x,
          current.y,
          current.z,
          diagonal.x,
          diagonal.y,
          diagonal.z,
        );
      }
    }
  }

  const features = [
    { cx: -0.34, cy: -0.32, cz: 0.62, rx: 0.16, ry: 0.055, steps: 30 },
    { cx: 0.34, cy: -0.32, cz: 0.62, rx: 0.16, ry: 0.055, steps: 30 },
    { cx: 0, cy: 0.48, cz: 0.67, rx: 0.28, ry: 0.075, steps: 36 },
  ];

  for (const feature of features) {
    for (let index = 0; index < feature.steps; index += 1) {
      const a = (index / feature.steps) * Math.PI * 2;
      const b = ((index + 1) / feature.steps) * Math.PI * 2;
      lineSegments.push(
        feature.cx + Math.cos(a) * feature.rx,
        feature.cy + Math.sin(a) * feature.ry,
        feature.cz,
        feature.cx + Math.cos(b) * feature.rx,
        feature.cy + Math.sin(b) * feature.ry,
        feature.cz,
      );
    }
  }

  const nose = [
    new THREE.Vector3(0, -0.16, 0.76),
    new THREE.Vector3(-0.08, 0.05, 0.82),
    new THREE.Vector3(0, 0.22, 0.86),
    new THREE.Vector3(0.08, 0.05, 0.82),
    new THREE.Vector3(0, -0.16, 0.76),
  ];

  for (let index = 0; index < nose.length - 1; index += 1) {
    const a = nose[index];
    const b = nose[index + 1];
    lineSegments.push(a.x, a.y, a.z, b.x, b.y, b.z);
  }

  return {
    particles: new Float32Array(particles),
    segments: new Float32Array(lineSegments),
  };
}

function FaceMesh() {
  const group = useRef<THREE.Group>(null);
  const lineRef = useRef<THREE.LineSegments>(null);
  const { pointer, size } = useThree();
  const compact = size.width < 720;
  const mesh = useMemo(() => createNeonatalMesh(compact), [compact]);

  const lineGeometry = useMemo(() => {
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute(
      "position",
      new THREE.BufferAttribute(mesh.segments, 3),
    );
    return geometry;
  }, [mesh.segments]);

  useFrame((state) => {
    const target = group.current;
    if (!target) {
      return;
    }
    const elapsed = state.clock.elapsedTime;
    target.rotation.y = elapsed * 0.16 + pointer.x * 0.22;
    target.rotation.x = Math.sin(elapsed * 0.46) * 0.08 - pointer.y * 0.12;
    target.rotation.z = Math.sin(elapsed * 0.28) * 0.035;
    target.position.y = Math.sin(elapsed * 0.8) * 0.045;

    if (lineRef.current) {
      const material = lineRef.current.material as THREE.LineBasicMaterial;
      material.opacity = 0.28 + Math.sin(elapsed * 1.7) * 0.08;
    }
  });

  return (
    <group ref={group} scale={compact ? 1.02 : 1.18}>
      <Points positions={mesh.particles} stride={3} frustumCulled>
        <PointMaterial
          transparent
          color="#8FFFE2"
          size={compact ? 0.012 : 0.017}
          sizeAttenuation
          depthWrite={false}
          opacity={0.9}
        />
      </Points>
      <lineSegments ref={lineRef} geometry={lineGeometry}>
        <lineBasicMaterial
          transparent
          color="#00BFA5"
          opacity={0.26}
          blending={THREE.AdditiveBlending}
        />
      </lineSegments>
      <mesh scale={[1.08, 1.18, 1.08]}>
        <sphereGeometry args={[1.05, compact ? 24 : 40, compact ? 12 : 20]} />
        <meshBasicMaterial
          color="#00BFA5"
          transparent
          opacity={0.018}
          wireframe
        />
      </mesh>
    </group>
  );
}

function MedicalCore() {
  const ring = useRef<THREE.Group>(null);

  useFrame((state) => {
    if (!ring.current) {
      return;
    }
    ring.current.rotation.z = state.clock.elapsedTime * -0.22;
    ring.current.rotation.x = Math.sin(state.clock.elapsedTime * 0.44) * 0.18;
  });

  return (
    <group ref={ring} position={[0, 0, -0.16]}>
      <mesh rotation={[Math.PI / 2, 0, 0]}>
        <torusGeometry args={[1.54, 0.006, 12, 160]} />
        <meshBasicMaterial color="#8A9BB2" transparent opacity={0.24} />
      </mesh>
      <mesh rotation={[Math.PI / 2.35, 0.3, 0]}>
        <torusGeometry args={[1.18, 0.005, 12, 128]} />
        <meshBasicMaterial color="#00BFA5" transparent opacity={0.24} />
      </mesh>
    </group>
  );
}

export function HolographicFaceScene() {
  return (
    <div className="absolute inset-0">
      <Canvas
        camera={{ position: [0, 0.08, 4.4], fov: 42 }}
        dpr={[1, 1.55]}
        gl={{ antialias: true, powerPreference: "high-performance" }}
      >
        <color attach="background" args={["#000000"]} />
        <fog attach="fog" args={["#000000", 4.2, 7]} />
        <ambientLight intensity={0.55} />
        <pointLight
          color="#00BFA5"
          intensity={4.2}
          position={[2.5, 1.4, 2.6]}
        />
        <pointLight
          color="#8A9BB2"
          intensity={1.6}
          position={[-2, -0.4, 2.2]}
        />
        <MedicalCore />
        <FaceMesh />
      </Canvas>
    </div>
  );
}
