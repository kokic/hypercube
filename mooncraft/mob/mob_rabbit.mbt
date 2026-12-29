///|
const RABBIT_MODEL_URL : String = "./assets/models/rabbit.gltf"

///|
const RABBIT_TEXTURE_URL : String = "./assets/images/entity/rabbit_white.png"

///|
pub fn rabbit_spec() -> MobSpec {
  {
    model_url: RABBIT_MODEL_URL,
    motion_url: Some("./assets/models/rabbit_motion.gltf"),
    arrival_animation: Some("animation.rabbit.arrival"),
    texture_url: RABBIT_TEXTURE_URL,
    render_y_offset: 0,
    scale: [1.0, 1.0, 1.0],
    // One flat grid cell per half-second hop.
    move_speed: 2.0,
    turn_speed: 16.0,
    idle_animation: "animation.rabbit.idle",
    walk_animation: "animation.rabbit.hop",
  }
}
