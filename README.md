
### Screenshot

![carved_pumpkin](./screenshot/carved_pumpkin.jpeg)
![biome_water](./screenshot/biome_water.jpeg)
![snowman](./screenshot/snowman.jpeg)

### Build

```sh
# cd browser && npm install # once
cd browser
npm run build
```

### Run

Requires a WebGPU-capable browser on HTTPS or localhost. This branch uses
WebGPU exclusively; initialization errors are shown in the save menu.

```sh
cd browser
npm run serve
```

### World Type

The `launchGame` browser entry point selects the world type (`browser/main.mbt`):

```js
if (!launchGame(seed, "Infinite", height, saveText)) {
  throw new Error("Cannot restore this world");
}
```

Supported play-world names:

- `Infinite`
- `Finite`
- `Flat`
- `PreClassic`

## Code structure

The repository is a MoonBit workspace (`moon.work`) with four modules:

- `cubical/` (engine): types, math, FFI, camera, shaders, glTF, block shapes and
  geometry, mesh generation, render models. WGSL lives in `cubical/shader/`;
  `cubical/webgpu/renderer.js` owns native GPU resources and render passes.
- `mooncraft/` (game core): `chunk/`, `level/`, `player/`, `entity/`, `mob/`,
  `block/`, `item/`, plus generation, commands, and blueprints.
- `browser/` (browser launcher): `client/` assembles the runtime and registers
  the browser APIs, `bridge/` calls back into JS, and `web/` holds the browser
  integration and assets.
- `minimal/`: a small standalone example.

## Asset Copyright Notice (Minecraft EULA)

- Files under `browser/web/assets` may contain textures or other resources derived from Minecraft.
- Minecraft and all related assets and intellectual property are owned by Mojang Studios / Microsoft.
- This project is an unofficial fan project and is not affiliated with, endorsed by, or sponsored by Mojang Studios or Microsoft.
- Use and redistribution of these assets must comply with the Minecraft EULA.
- If you plan to publish or commercialize this project, replace `browser/web/assets` resources with original or properly licensed assets.

Reference: https://www.minecraft.net/eula

## Acknowledgments

- Zhuowei Zhang
