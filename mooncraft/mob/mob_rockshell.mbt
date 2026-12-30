///|
const ROCKSHELL_WARN : String = "animation.rockshell.warn"

///|
const ROCKSHELL_STRIKE : String = "animation.rockshell.strike"

///|
const ROCKSHELL_HURT : String = "animation.rockshell.hurt"

///|
let rockshell_loot : @player.InventoryStack = @player.InventoryStack::new(
  @item.ROCKSHELL_PLATE, @item.Item,
)

///|
fn rockshell_spec() -> MobSpec {
  {
    model_url: "./assets/models/rockshell.gltf",
    motion_url: None,
    arrival_animation: None,
    texture_url: "./assets/images/entity/rockshell.svg",
    render_y_offset: 0,
    scale: [1.0, 1.0, 1.0],
    move_speed: 2.2,
    turn_speed: 16.0,
    idle_animation: "animation.rockshell.idle",
    walk_animation: "animation.rockshell.walk",
  }
}
