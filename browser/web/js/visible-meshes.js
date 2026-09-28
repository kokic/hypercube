// Reuse the queues each frame; transparent entity draws join the same queue later.
export function createVisibleMeshes() {
  const visibleMeshes = [];
  const normalMeshes = [];
  const leafMeshes = [];
  const transparentDraws = [];

  function collect(chunkMeshes, camera, fov, renderDistance, size, meshSectionSize) {
    const maxVisibleDist = (renderDistance + 1.2) * size;
    const maxVisibleDistSq = maxVisibleDist * maxVisibleDist;
    const chunkRadius = meshSectionSize * 0.9;
    const coneCos = Math.cos(Math.min(fov * 0.65, Math.PI * 0.95));
    visibleMeshes.length = 0;
    normalMeshes.length = 0;
    leafMeshes.length = 0;
    transparentDraws.length = 0;
    for (const chunkMesh of chunkMeshes.values()) {
      if (!(chunkMesh?.sections instanceof Map)) continue;
      for (const mesh of chunkMesh.sections.values()) {
        const dx = mesh.centerX - camera.position[0];
        const dy = mesh.centerY - camera.position[1];
        const dz = mesh.centerZ - camera.position[2];
        const distSq = dx * dx + dy * dy + dz * dz;
        if (distSq > maxVisibleDistSq) continue;
        const dist = Math.sqrt(distSq);
        if (dist > chunkRadius) {
          const dot = dx * camera.direction[0] +
            dy * camera.direction[1] +
            dz * camera.direction[2];
          if (dot < -chunkRadius) continue;
          if (dot < coneCos * dist - chunkRadius) continue;
        }
        visibleMeshes.push(mesh);
        if (mesh.normal?.count > 0) normalMeshes.push(mesh.normal);
        if (mesh.leaf?.count > 0) leafMeshes.push(mesh.leaf);
        if (mesh.translucent?.count > 0) {
          transparentDraws.push({ distanceSquared: distSq, kind: "block", mesh: mesh.translucent });
        }
        if (mesh.water?.count > 0) {
          transparentDraws.push({ distanceSquared: distSq, kind: "water", mesh: mesh.water });
        }
      }
    }

  }

  return { visibleMeshes, normalMeshes, leafMeshes, transparentDraws, collect };
}
