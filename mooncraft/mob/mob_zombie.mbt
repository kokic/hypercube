///|
const ZOMBIE_MODEL_URL : String = "./assets/models/zombie.gltf"

///|
const ZOMBIE_TEXTURE_URL : String = "./assets/images/entity/zombie.png"

///|
const ZOMBIE_ATTACK_ANIMATION : String = "animation.zombie.attack"

///|
const ZOMBIE_ATTACK_SECONDS : Double = 0.5

///|
fn MobRuntime::tick_zombie_attack(
  self : MobRuntime,
  delta : Double,
  animations : Array[(String, String)],
) -> Unit {
  guard self.zombie_attack_remaining > 0.0 else { return }
  let remaining = self.zombie_attack_remaining - delta
  if remaining > 0.0 && !self.navigation_requests.contains(ZOMBIE_0_ID) {
    self.zombie_attack_remaining = remaining
  } else {
    self.zombie_attack_remaining = 0.0
    animations.push((ZOMBIE_0_ID, zombie_spec().idle_animation))
  }
}

///|
pub fn zombie_spec() -> MobSpec {
  {
    model_url: ZOMBIE_MODEL_URL,
    motion_url: None,
    arrival_animation: None,
    texture_url: ZOMBIE_TEXTURE_URL,
    render_y_offset: 0,
    scale: [1.0, 1.0, 1.0],
    move_speed: 2.25,
    turn_speed: 12.0,
    idle_animation: "none",
    walk_animation: "animation.zombie.walk",
  }
}
