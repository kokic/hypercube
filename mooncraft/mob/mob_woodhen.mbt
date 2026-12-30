///|
fn woodhen_spec() -> MobSpec {
  {
    model_url: "./assets/models/chicken.gltf",
    motion_url: Some("./assets/models/woodhen_motion.gltf"),
    arrival_animation: None,
    texture_url: "./assets/images/entity/woodhen.png",
    render_y_offset: 0,
    scale: [1.0, 1.0, 1.0],
    move_speed: 1.55,
    turn_speed: 16.0,
    idle_animation: "animation.woodhen.idle",
    walk_animation: "animation.woodhen.walk",
  }
}
