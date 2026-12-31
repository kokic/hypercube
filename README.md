
### Screenshot

![carved_pumpkin](./screenshot/carved_pumpkin.jpeg)
![biome_water](./screenshot/biome_water.jpeg)
![snowman](./screenshot/snowman.jpeg)

### Build

From the repository root, with a MoonBit toolchain that includes `moonx`
and `moonbitlang/core/async`:

```sh
moonx build.mbtx
```

The script runs `moon build --release` and stages the native ES modules, HTML
and assets outside `browser/.dist/`. It replaces changed files by rename, with
`index.html` last, without moving the site root or pruning extra files. Static
browsing can continue. Publication is per file, not a site-wide transaction;
reload after the build finishes to avoid mixing module versions. Running
`moon build --release` alone updates `_build/`, not the site.

Serve only `browser/.dist/`, either at `/` or under a path such as `/mooncraft/`.
Serve `.js` files with a JavaScript MIME type. Modules load separately and their
filenames do not include content hashes. Use `Cache-Control: no-cache` to
revalidate them instead of treating them as immutable.

### Run

Requires a WebGPU-capable browser on HTTPS or localhost. This branch uses
WebGPU exclusively; initialization errors are shown in the save menu.

For local development, install [miniserve](https://github.com/svenstaro/miniserve)
on your PATH, then run from the repository root and open `http://localhost:8089/`:

```sh
npm --prefix browser run serve
```

This command allows image uploads under `assets/` without enabling overwrite.
Keep `OVERWRITE_FILES` unset. Finish uploads before rebuilding and don't run
concurrent writers or builds. The static server itself need not stop.

The build records project asset hashes in `_build/browser-assets.json`. It
replaces a differing asset only when the live file matches its last recorded
hash. If the hash is missing or doesn't match, inspect the reported path and
move the conflicting file outside the site before retrying.
For public deployment, build from a clean checkout to exclude local uploads
and obsolete files.

### World Type

Choose a terrain type and **Creative** (default) or **Survival** before clicking
**New Save**. Survival starts empty-handed. **Open** restores the saved mode
and inventory. Design worlds use the blueprint editor instead.

In `browser/main.mbt`, `launchNewGame(seed, worldType, height, gameMode)` takes
one of the names returned by `getStartingGameModes()` and returns a boolean.
For an existing save, `decodeSave(saveText)` returns a summary and a launch
callback, or no result for invalid data. Pass the seed, world type and height
from `summary` to `try_launch(seed, worldType, height)` on the same result.
Only `"started"` allows the caller to attach a save writer; `"invalid-data"`
and `"no-safe-position"` leave the save untouched.

**Open** reads the latest record. If another tab changes or deletes it during
play, **Save and Quit** leaves the session open and does not overwrite or
recreate the world. Choose **Save a Copy and Quit** to keep your current
progress in a separate world, or **Resume Game** to keep playing before
saving a copy. Closing the tab without saving loses your changes.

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
- [`minimal/`](minimal/README.md): a standalone example. Build it separately
  from the repository root with `moonx minimal/build.mbtx`.

## Asset Copyright Notice (Minecraft EULA)

- Files under `browser/web/assets` may contain textures or other resources derived from Minecraft.
- Minecraft and all related assets and intellectual property are owned by Mojang Studios / Microsoft.
- This project is an unofficial fan project and is not affiliated with, endorsed by, or sponsored by Mojang Studios or Microsoft.
- Use and redistribution of these assets must comply with the Minecraft EULA.
- If you plan to publish or commercialize this project, replace `browser/web/assets` resources with original or properly licensed assets.

Reference: https://www.minecraft.net/eula

## Acknowledgments

- Zhuowei Zhang
