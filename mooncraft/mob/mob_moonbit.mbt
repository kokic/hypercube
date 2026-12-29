///|
pub fn moonbit_spec() -> MobSpec {
  {
    model_url: "./assets/models/moonbit.gltf",
    motion_url: Some("./assets/models/moonbit_motion.gltf"),
    arrival_animation: Some("animation.moonbit.arrival"),
    texture_url: "./assets/images/entity/moonbit.png",
    render_y_offset: 0,
    scale: [1.0, 1.0, 1.0],
    // One level grid cell per 0.6 s bounce, including the landing squash.
    move_speed: 1.0 / 0.6,
    turn_speed: 16.0,
    idle_animation: "animation.moonbit.idle",
    walk_animation: "animation.moonbit.walk",
  }
}
