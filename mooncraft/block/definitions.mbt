///|
pub using @genus {type Waymark, waymarks}

///|
// STATUS: INCOMPLETE - this is not a full Minecraft registry; many categories
// and block behaviors are data-only or absent.
let base_blocks : Array[Block] = [
  // Basic (id: 0)
  Block::create(
    @schema.AIR_NAME,
    [],
    opacity=0,
    alpha_mode=AlphaMode::Cutout,
    occlusion_cull=false,
    shape=Shape::Air,
    category=@item.None,
  ),
  Block::create("stone", ["stone"]),
  ..create_facing_group(
    "deepslate",
    ["deepslate_top", "deepslate"],
    facing=Facing::Axis,
  ),
  Block::create("bedrock", ["bedrock"]),
  Block::create("obsidian", ["obsidian"]),
  Block::create("classic.obsidian", ["classic/obsidian"]),
  Block::create("crying_obsidian", ["crying_obsidian"]),
  Block::create("glowing_obsidian", ["pre-classic/glowing_obsidian"]),

  // Terrain
  Block::create("grass_snow", ["snow", "dirt", "grass_side_snowed"]),
  Block::create("classic.grass_snow", [
    "classic/snow", "dirt", "classic/grass_side_snowed",
  ]),
  ..[
    "snow", "gravel", "ice", "coal_ore", "iron_ore", "gold_ore", "diamond_ore", "lapis_ore",
    "redstone_ore", "emerald_ore",
  ].map(v => Block::create("classic." + v, ["classic/" + v])),
  Block::create("clay", ["clay"]),

  // Land
  Block::create("dirt", ["dirt"]),
  Block::create("grass", ["grass_carried", "dirt", "grass_side_carried"]),
  Block::create(
    "grass_path",
    ["grass_path_top", "dirt", "grass_path_side"],
    shape=Shape::GrassPath,
    opacity=14,
    alpha_mode=AlphaMode::Opaque,
  ),
  Block::create("pre-classic.grass", [
    "pre-classic/grass_carried", "dirt", "grass_side_carried",
  ]),
  Block::create("cobblestone", ["cobblestone"]),
  Block::create("pre-classic.cobblestone", ["pre-classic/cobblestone"]),

  // Liquid
  Block::create(
    "water",
    ["water_still"],
    shape=Shape::Liquid,
    occlusion_cull=false,
    same_block_cull=true,
    alpha_mode=AlphaMode::Translucent,
    material=Material::Water,
    opacity=1,
  ),
  Block::create(
    "lava",
    ["pre-classic/lava_still"],
    shape=Shape::Liquid,
    occlusion_cull=false,
    same_block_cull=true,
    alpha_mode=AlphaMode::Cutout,
    luminance=15,
  ),

  // Artifact
  Block::create("bricks", ["bricks"]),
  ..Block::create_with_classic("gold_block", ["gold_block"]),
  Block::create("pumpkin", ["pumpkin_top", "pumpkin_top", "pumpkin_side"]),
  ..create_facing_group(
    "carved_pumpkin",
    [
      "carved_pumpkin", "pumpkin_side", "pumpkin_top", "pumpkin_top", "pumpkin_side",
      "pumpkin_side",
    ],
    facing=Facing::Horizontal,
  ),
  ..create_facing_group(
    "piston_sticky",
    [
      "piston_top_sticky", "piston_bottom", "piston_side", "piston_side", "piston_side",
      "piston_side",
    ],
    facing=Facing::Six,
  ),

  // Desert
  Block::create("sand", ["sand"]),
  Block::create("sandstone", [
    "sandstone_top", "sandstone_bottom", "sandstone_normal",
  ]),
  Block::create("sandstone_carved", [
    "sandstone_top", "sandstone_bottom", "sandstone_carved",
  ]),
  Block::create("sandstone_smooth", [
    "sandstone_top", "sandstone_bottom", "sandstone_smooth",
  ]),
  ..Block::create_with_classic(
    "cactus",
    ["cactus_top", "cactus_bottom", "cactus_side"],
    shape=Shape::Cactus,
    occlusion_cull=false,
    opacity=0,
    alpha_mode=AlphaMode::Cutout,
  ),
  Block::create(
    "glass",
    ["glass"],
    occlusion_cull=false,
    same_block_cull=true,
    opacity=0,
    alpha_mode=AlphaMode::Cutout,
  ),
  Block::create("tnt", ["tnt_top", "tnt_bottom", "tnt_side"]),

  // Trees
  ..wood_families.iter().flat_map(wood => wood.create_logs().iter()).to_array(),
  ..create_oak_leaves_group(),
  oak_wood.create_planks(),

  // Wool
  ..[
    "black", "blue", "brown", "cyan", "gray", "green", "light_blue", "light_gray",
    "lime", "magenta", "orange", "pink", "purple", "red", "white", "yellow",
  ].map(v => Block::create("\{v}_wool", ["\{v}_wool"])),

  // Nether
  Block::create("netherrack", ["netherrack"]),

  // Miscellaneous
  Block::create("redstone_block", ["redstone_block"]),
  ..create_torch_group("torch", ["torch"], Shape::Torch, luminance=14),
  ..create_torch_group(
    "redstone_torch",
    ["redstone_torch"],
    Shape::RedstoneTorch,
    luminance=7,
  ),
  ..create_torch_group(
    "classic.redstone_torch",
    ["classic/redstone_torch"],
    Shape::RedstoneTorchClassic,
    luminance=7,
  ),
  ..create_torch_group("soul_torch", ["soul_torch"], Shape::Torch, luminance=14),
  ..create_torch_group(
    "copper_torch",
    ["copper_torch"],
    Shape::Torch,
    luminance=14,
  ),
]

///|
pub struct SlabFamily {
  source : Block
  horizontal : String
  vertical : String
}

///|
fn SlabFamily::new(source : Block, stem : String) -> SlabFamily {
  {
    source,
    horizontal: "\{stem}_slab",
    vertical: "\{stem}_vertical_slab",
  }
}

///|
let initial_slab_families : Array[SlabFamily] = {
  fn family(name : String, stem : String) -> SlabFamily {
    let source = base_blocks.iter().find_first(b => b.name == name).unwrap()
    SlabFamily::new(source, stem)
  }

  [
    family("stone", "stone"),
    family("deepslate", "deepslate"),
    family(oak_wood.planks, oak_wood.stem),
    family("cobblestone", "cobblestone"),
    family("bricks", "brick"),
    family("sandstone", "sandstone"),
    family("sandstone_smooth", "smooth_sandstone"),
    family("sandstone_carved", "cut_sandstone"),
  ]
}

///|
let initial_blocks : Array[Block] = [
  ..base_blocks,
  // Keep the existing ID order: all horizontal slabs, then all vertical slabs.
  ..initial_slab_families.map(create_slab_group).flatten(),
  ..initial_slab_families.map(create_vertical_slab_group).flatten(),

  create_sapling(Oak, "oak_sapling", "oak_sapling"),
  ..create_berry_bush_group(),
  Block::create("barrel", ["barrel_top", "barrel_bottom", "barrel_side"]),
  ..oak_wood.create_fence_gate(),
  ..oak_wood.create_door(),
  ..create_facing_group(
    "furnace",
    [
      "furnace_front_off", "furnace_side", "furnace_top", "furnace_top", "furnace_side",
      "furnace_side",
    ],
    facing=Horizontal,
  ),
  ..create_facing_group(
    "camp_cot",
    ["cyan_wool", "white_wool", oak_wood.texture],
    facing=Horizontal,
    shape=CampCot,
  ),
  ..create_lantern_group(),
  ..create_ladder_group(),
  ..oak_wood.create_stairs(),
  Block::create(
    "farmland",
    ["farmland_moist", "dirt", "dirt"],
    category=@item.None,
  ),
  ..create_wheat_group(),
  create_leaves("classic.spruce_leaves", "classic/spruce_leaves"),
  oak_wood.create_fence(),
  Block::create(
    "glass_pane",
    ["glass_pane_top", "glass"],
    shape=Pane,
    occlusion_cull=false,
    opacity=0,
    alpha_mode=Cutout,
  ),

  create_sapling(Spruce, "classic.spruce_sapling", "classic/spruce_sapling"),
  ..oak_wood.create_trapdoor(),
  ..waymarks.iter().flat_map(kind => {
    let symbol = match kind {
      Mine => "light_gray_wool"
      Farm => "yellow_wool"
      Dock => "cyan_wool"
    }
    create_facing_group(
      kind.name(),
      [symbol, "gray_wool", oak_wood.texture],
      facing=Horizontal,
      shape=Shape::Waymark(kind),
    ).iter()
  }).to_array(),

  // glTF model block (demo): geometry is baked from ./assets/models/zombie.gltf
  // into the chunk mesh. "zombie" packs at its native 64x32 resolution in the
  // arbitrary-resolution texture atlas.
  // Block::create(
  //   "zombie",
  //   ["zombie"],
  //   shape=Shape::Gltf,
  //   occlusion_cull=false,
  //   opacity=0,
  //   alpha_mode=AlphaMode::Cutout,
  // ),
]

///|
priv struct BlockCatalog {
  blocks : Array[Block]
  slab_families : Array[SlabFamily]
  lit_furnace_id : BlockId
}

///|
let catalog : BlockCatalog = {
  let blocks = initial_blocks.copy()
  let slab_families = initial_slab_families.copy()
  // The render-only furnace variant precedes all later additions in ID order.
  let lit_furnace_id = alloc_block_id()
  for wood in additional_woods {
    let planks = wood.create_planks()
    let slabs = SlabFamily::new(planks, wood.stem)
    slab_families.push(slabs)
    blocks.push(planks)
    blocks.append(create_slab_group(slabs))
    blocks.append(create_vertical_slab_group(slabs))
    blocks.append(wood.create_stairs())
    blocks.push(wood.create_fence())
    blocks.append(wood.create_fence_gate())
    blocks.append(wood.create_trapdoor())
    blocks.append(wood.create_door())
  }
  blocks.push(create_leaves("classic.dark_oak_leaves", "classic/dark_oak_leaves"))
  blocks.push(
    create_sapling(DarkOak, "classic.dark_oak_sapling", "classic/dark_oak_sapling"),
  )
  { blocks, slab_families, lit_furnace_id, }
}

///|
pub let blocks : Array[Block] = catalog.blocks

///|
pub let slab_families : Array[SlabFamily] = catalog.slab_families

///|
fn create_ladder_group() -> Array[Block] {
  let id = alloc_block_id()
  [@genus.HorizontalFacing::PosX, NegX, PosZ, NegZ].map(direction => {
    let state = direction.state()
    Block::unsafe_create_with_specified_id(
      @genus.HorizontalFacing::unique_name("ladder", state),
      ["ladder"],
      id,
      state~,
      shape=Ladder(direction),
      facing=Horizontal,
      category=if state == 0 { @item.Block } else { @item.None },
      occlusion_cull=false,
      same_block_cull=false,
      opacity=0,
      alpha_mode=Cutout,
    )
  })
}

///|
fn create_lantern_group() -> Array[Block] {
  let lantern = Block::create(
    "lantern",
    ["torch", "gold_block", "furnace_top"],
    shape=Lantern,
    occlusion_cull=false,
    same_block_cull=false,
    opacity=0,
    luminance=15,
  )
  [
    lantern,
    { ..lantern, name: "lantern:hanging", state: 1, category: @item.None },
  ]
}

///|
fn create_torch_group(
  base : String,
  faces : FixedArray[String],
  shape : Shape,
  luminance~ : Int32 = 0,
) -> Array[Block] {
  let id = alloc_block_id()
  Array::makei(@genus.torch_mounts.length(), i => {
    let mount = @genus.torch_mounts[i]
    Block::unsafe_create_with_specified_id(
      mount.unique_name(base),
      faces,
      id,
      state=mount.state,
      shape~,
      category=if mount.face is PosY { @item.Block } else { @item.None },
      occlusion_cull=false,
      opacity=0,
      alpha_mode=AlphaMode::Cutout,
      luminance~,
    )
  })
}

///|
pub fn variant_name(base : String, facing : Facing, state : UInt32) -> String {
  match facing {
    Facing::Axis => @genus.Log::unique_name(base, state)
    Facing::Horizontal => @genus.HorizontalFacing::unique_name(base, state)
    Facing::Six => @genus.SixFacing::unique_name(base, state)
    Facing::None => base
  }
}

///|
fn create_facing(
  base : String,
  state : UInt32,
  faces : FixedArray[String],
  facing : Facing,
  id : BlockId,
  shape~ : Shape = Shape::Cube,
  category~ : @item.Category = @item.Block,
) -> Block {
  let full_cube = shape is Cube
  // Orientation changes the registry name, not the material of the family.
  let block = Block::unsafe_create_with_specified_id(
    base,
    occlusion_cull=full_cube,
    same_block_cull=full_cube,
    opacity=if full_cube { 15 } else { 0 },
    state~,
    facing~,
    shape~,
    category~,
    faces,
    id,
  )
  { ..block, name: variant_name(base, facing, state), }
}

///|
fn create_facing_group(
  base : String,
  faces : FixedArray[String],
  facing~ : Facing = Facing::None,
  shape~ : Shape = Shape::Cube,
) -> Array[Block] {
  let id = alloc_block_id()
  match facing {
    Facing::Axis =>
      [
        create_facing(base, 0, faces, facing, id, shape~),
        create_facing(base, 1, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 2, faces, facing, id, shape~, category=@item.None),
      ]
    Facing::Horizontal =>
      [
        create_facing(base, 0, faces, facing, id, shape~),
        create_facing(base, 1, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 2, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 3, faces, facing, id, shape~, category=@item.None),
      ]
    Facing::Six =>
      [
        create_facing(base, 0, faces, facing, id, shape~),
        create_facing(base, 1, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 2, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 3, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 4, faces, facing, id, shape~, category=@item.None),
        create_facing(base, 5, faces, facing, id, shape~, category=@item.None),
      ]
    Facing::None => [create_facing(base, 0, faces, facing, id, shape~)]
  }
}

///|
fn create_panel_group(
  base : String,
  faces : FixedArray[String],
  shape : (@genus.HingedPanel) -> Shape,
) -> Array[Block] {
  let id = alloc_block_id()
  @genus.hinged_panels.map(panel => {
    let state = panel.state()
    Block::unsafe_create_with_specified_id(
      panel.unique_name(base),
      faces,
      id,
      state~,
      shape=shape(panel),
      facing=Horizontal,
      category=if state == 0 { @item.Block } else { @item.None },
      occlusion_cull=false,
      same_block_cull=false,
      opacity=0,
    )
  })
}

///|
fn create_door_group(base : String, faces : FixedArray[String]) -> Array[Block] {
  let id = alloc_block_id()
  @genus.doors.map(door => {
    let state = door.state()
    Block::unsafe_create_with_specified_id(
      door.unique_name(base),
      faces,
      id,
      state~,
      shape=Door(door),
      facing=Horizontal,
      category=if state == 0 { @item.Block } else { @item.None },
      occlusion_cull=false,
      same_block_cull=false,
      opacity=0,
    )
  })
}

///|
fn create_sapling(species : TreeSpecies, name : String, texture : String) -> Block {
  Block::create(
    name,
    [texture],
    shape=Plant(Sapling(species)),
    occlusion_cull=false,
    same_block_cull=false,
    opacity=0,
    alpha_mode=Cutout,
  )
}

///|
fn create_berry_bush_group() -> Array[Block] {
  let shoot = Block::create(
    "berry_shoot",
    ["sweet_berry_bush_stage0"],
    shape=Plant(BerryShoot),
    occlusion_cull=false,
    same_block_cull=false,
    opacity=0,
    alpha_mode=Cutout,
  )
  [
    shoot,
    {
      ..shoot,
      name: "berry_bush",
      state: 1,
      category: @item.None,
      shape: Plant(BerryBush),
      faces: TextureNames::isotropic("sweet_berry_bush_stage1"),
    },
    {
      ..shoot,
      name: "ripe_berry_bush",
      state: 2,
      category: @item.None,
      shape: Plant(RipeBerryBush),
      faces: TextureNames::isotropic("sweet_berry_bush_stage3"),
    },
  ]
}

///|
fn create_wheat_group() -> Array[Block] {
  let id = alloc_block_id()
  fn stage(
    state : UInt32,
    name : String,
    plant : Plant,
    texture : String,
  ) -> Block {
    Block::unsafe_create_with_specified_id(
      name,
      [texture],
      id,
      state~,
      shape=Plant(plant),
      category=@item.None,
      occlusion_cull=false,
      same_block_cull=false,
      opacity=0,
      alpha_mode=Cutout,
    )
  }

  [
    stage(0, "wheat_shoot", WheatShoot, "wheat_stage0"),
    stage(1, "wheat_sprout", WheatSprout, "wheat_stage2"),
    stage(2, "wheat_head", WheatHead, "wheat_stage5"),
    stage(3, "ripe_wheat", RipeWheat, "wheat_stage7"),
  ]
}

///|
fn create_leaves(name : String, texture : String) -> Block {
  Block::create(
    name,
    [texture],
    material=Material::TintedLeaf,
    occlusion_cull=false,
    same_block_cull=false,
    opacity=0,
  )
}

///|
fn create_oak_leaves_group() -> Array[Block] {
  let oak = create_leaves("oak_leaves", "oak_leaves")
  [
    oak,
    create_leaves("classic.oak_leaves", "classic/oak_leaves"),
    {
      ..oak,
      name: "fruiting_oak_leaves",
      state: 1,
      category: @item.None,
      faces: TextureNames::isotropic("fruiting_oak_leaves"),
    },
  ]
}

///|
fn Block::cut_slab(self : Block, name : String, shape : Shape) -> Block {
  {
    ..self,
    name,
    id: alloc_block_id(),
    occlusion_cull: false,
    opacity: 0,
    shape,
    facing: None,
  }
}

///|
fn create_slab_group(family : SlabFamily) -> Array[Block] {
  let base = family.horizontal
  let slab = family.source.cut_slab(base, Slab)
  [
    slab,
    {
      ..slab,
      name: @genus.Slab::unique_name(base, 1),
      state: 1,
      category: @item.None,
    },
    {
      ..slab,
      name: @genus.Slab::unique_name(base, @genus.SLAB_DOUBLE_STATE),
      state: @genus.SLAB_DOUBLE_STATE,
      occlusion_cull: true,
      opacity: 15,
      category: @item.None,
    },
  ]
}

///|
fn create_vertical_slab_group(family : SlabFamily) -> Array[Block] {
  let base = family.vertical
  let slab = family.source.cut_slab(base, VerticalSlab)
  [
    slab,
    ..[1U, 2U, 3U].map(state => {
      ..slab,
      name: @genus.VerticalSlab::unique_name(base, state),
      state,
      category: @item.None,
    }),
    {
      ..slab,
      name: @genus.VerticalSlab::unique_name(
        base,
        @genus.VERTICAL_SLAB_DOUBLE_STATE,
      ),
      state: @genus.VERTICAL_SLAB_DOUBLE_STATE,
      occlusion_cull: true,
      opacity: 15,
      category: @item.None,
    },
  ]
}

///|
fn Block::create_with_classic(
  name : @schema.UniqueID,
  state~ : UInt32 = 0,
  occlusion_cull~ : Bool = true,
  same_block_cull~ : Bool = false,
  luminance~ : Int32 = 0,
  opacity~ : Int32 = 15,
  alpha_mode~ : AlphaMode = AlphaMode::Opaque,
  shape~ : Shape = Shape::Cube,
  facing~ : Facing = Facing::None,
  material~ : Material = Material::Normal,
  category~ : @item.Category = @item.Block,
  faces : FixedArray[String],
) -> Array[Block] {
  [
    Block::create(
      name,
      state~,
      occlusion_cull~,
      same_block_cull~,
      luminance~,
      opacity~,
      alpha_mode~,
      shape~,
      facing~,
      material~,
      category~,
      faces,
    ),
    Block::create(
      "classic." + name,
      state~,
      occlusion_cull~,
      same_block_cull~,
      luminance~,
      opacity~,
      alpha_mode~,
      shape~,
      facing~,
      material~,
      category~,
      faces.map(s => "classic/" + s),
    ),
  ]
}

///|
pub fn Block::is_air(block : Block) -> Bool {
  block.id == 0
}

///|
pub fn Block::is_water(block : Block) -> Bool {
  block.material.is_water()
}

///|
pub fn Block::is_lava(block : Block) -> Bool {
  block.name == "lava"
}

///|
pub fn Block::is_cactus(block : Block) -> Bool {
  block.name == "cactus" || block.name == "classic.cactus"
}
