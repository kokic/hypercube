# Minimal instance

An independent browser app using only `kokic/cubical`. No textures, inventory,
hotbar, mobs, save menu, or dependency on `mooncraft/` or `browser/`.

From this directory:

```sh
npm run build
npm run serve
```

Open http://127.0.0.1:8090. Requires MoonBit, Node.js and WebGPU; no npm install
is needed. Drag to orbit and scroll to zoom. Rebuild and refresh after edits.

## Authoring

Edit `scene.mbt`. `Scene::new()` creates a world with a white background. Configure
the background in `create_scene()` when initializing the world, for example:

```moonbit
let scene = Scene::new(background="#ebf2ff")
let world = scene.world
let silver = @util.rgba("#bfc4cc")
```

Return the scene from `create_scene()`. `World::set_block(x, y, z, Some(color))`
places or recolors an opaque cube; `None` removes it. `World::fill(min, max, color)`
uses half-open bounds. Writes allocate 16³ chunks on demand, including at negative
coordinates.
Use the existing `@util.rgba("#RRGGBB")` for block colors. Voxel storage uses
`@util.Rgba` directly. Rendering combines a fixed directional light,
soft cast shadows, ambient light and voxel ambient occlusion. The light stays in
place as you orbit the scene.

After a batch of edits, `World::take_mesh_updates()` returns replacement meshes
for dirty chunks and consumes that pending work. Submit every returned mesh to
the renderer; a mesh with zero vertices removes an old chunk mesh. Adjacent
chunk boundaries are updated automatically. Each world has its own data and
pending updates. The initial browser entry submits one batch; a future animated
scene should submit another batch after each group of runtime edits.

## Scope of the extraction

- `cubical/voxel/geometry`: existing Mooncraft cube faces, box corner transforms,
  block addressing and changed-voxel boundary calculations.
  Mooncraft re-exports these types from their original packages.
- `cubical/voxel`: new minimal opaque-color storage and exposed-face meshing,
  using that shared geometry. It has no game-specific registries or JS callbacks.
- `cubical/voxel/storage`: shared padded-region sampling for minimal meshes and
  Mooncraft's chunk/section meshes. Storage and mesh regions may differ in size;
  missing neighbors use the caller's empty value, and chunk lookups are cached
  for each sampling operation.
- `cubical/shader/solid.mbt`: texture-free vertex-color shaders.
- `minimal/web`: this instance's renderer, input and page. Not shared with browser.

This is intentionally a small editable scene runtime, not a replacement for
Mooncraft's streaming, lighting, special block shapes or procedural generation.
Those systems stay in `mooncraft/` until another instance actually needs them.
No block IDs, persistence format, transparency or physics are introduced here.

The build selects only the `minimal` MoonBit entry and copies its generated ES
module plus the three local web files into `.dist/`. It does not copy any assets.
