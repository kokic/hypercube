///|
priv struct MobOrders {
  height : Int32
  rest : @gltf.AnimationRequest
  glance : Glance?
  actions : Map[String, @gltf.AnimationRequest]
}

///|
fn MobSpec::orders(
  self : MobSpec,
  kind : @entity.MobKind,
  scale_y : Double,
) -> MobOrders {
  let actions : Map[String, @gltf.AnimationRequest] = Map([])
  fn register(clip : String) -> Unit {
    // Only named motions have an action suffix. A bind pose ("none") isn't a clip.
    if clip.rev_split_once(".") is Some((_, action)) {
      actions[action.to_owned()] = Once(clip, self.idle_animation)
    }
  }
  register(self.idle_animation)
  register(self.walk_animation)
  if self.arrival_animation is Some(clip) {
    register(clip)
  }
  match kind {
    Zombie => register(ZOMBIE_ATTACK_ANIMATION)
    Snowman => {
      register(SNOWMAN_WALK_ANIMATION)
      register(SNOWMAN_STRONGER_ANIMATION)
    }
    Rabbit | Moonbit | Woodhen | Rockshell => ()
  }
  {
    height: navigation_height(kind, scale_y),
    rest: Named(self.idle_animation),
    glance: Glance::for_mob(kind),
    actions,
  }
}

///|
pub fn MobRuntime::animation_targets(self : MobRuntime) -> Iter[String] {
  self.commandable.keys()
}

///|
pub fn MobRuntime::animation_names(
  self : MobRuntime,
  id : String,
) -> Iter[String]? {
  self.commandable.get(id).map(orders => {
    if self.is_moving(id) { Iter::empty() } else { orders.actions.keys() }
  })
}

///|
pub fn MobRuntime::play_animation(
  self : MobRuntime,
  id : String,
  action : String?,
) -> Bool {
  guard self.commandable.get(id) is Some(orders) else { return false }
  if self.is_moving(id) {
    // Walking already is the automatic pose. Don't restart a stride mid-step.
    return action is None
  }
  let request = match action {
    None => orders.rest
    Some(name) => {
      guard orders.actions.get(name) is Some(request) else { return false }
      request
    }
  }
  if id == ZOMBIE_0_ID {
    self.zombie_attack_remaining = 0.0
  }
  self.animation_requests[id] = request
  true
}
