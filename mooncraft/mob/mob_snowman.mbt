///|
const SNOWMAN_MODEL_URL : String = "./assets/models/snowman_on.gltf"

///|
const SNOWMAN_TEXTURE_URL : String = "./assets/images/entity/snowman_face.png"

///|
const SNOWMAN_WALK_ANIMATION : String = "animation.mutant-snowman.walk"

///|
const SNOWMAN_STRONGER_ANIMATION : String = "animation.mutant-snowman.stronger"

///|
pub fn snowman_spec() -> MobSpec {
  {
    model_url: SNOWMAN_MODEL_URL,
    motion_url: Some("./assets/models/snowman_motion.gltf"),
    arrival_animation: Some("animation.mutant-snowman.arrival"),
    texture_url: SNOWMAN_TEXTURE_URL,
    render_y_offset: 0,
    scale: [1.0, 1.0, 1.0],
    // Each planted foot moves back 0.72 model units over 0.72 s of the 1.2 s cycle.
    move_speed: 1.0,
    turn_speed: 8.0,
    idle_animation: "animation.mutant-snowman.idle",
    walk_animation: "animation.mutant-snowman.heavy_walk",
  }
}
