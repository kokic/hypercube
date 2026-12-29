///|
const ZOMBIE_0_ID : String = "zombie_0"

///|
const RABBIT_0_ID : String = "rabbit_0"

///|
const DEMO_RIDER_ID : String = "zombie_1"

///|
const RIDING_ANIMATION : String = "riding"

///|
const DEMO_RABBIT_SCALE : Double = 4.0

///|
const RIDER_SEAT_Y : Double = 0.625

///|
let demo_seat_behind : Double = DEMO_RABBIT_SCALE * 0.3125

///|
let demo_seat_above : Double = DEMO_RABBIT_SCALE * 0.515625 - RIDER_SEAT_Y

///|
fn MobSpec::default_scale(self : MobSpec, id : String) -> Array[Double] {
  if id == RABBIT_0_ID {
    [DEMO_RABBIT_SCALE, DEMO_RABBIT_SCALE, DEMO_RABBIT_SCALE]
  } else {
    self.scale
  }
}

///|
/// The logical seat stays at rest on the rabbit. Only rendering inherits the
/// animated back, so saving halfway through a hop can't bake in its height.
fn MobRuntime::bind_demo_ride(self : MobRuntime) -> Bool {
  guard self.entity_runtime.kind(RABBIT_0_ID) is Some(Mob(Rabbit)) &&
    self.entity_runtime.kind(DEMO_RIDER_ID) is Some(Mob(Zombie)) else { false }
  self.entity_runtime.follow(
    DEMO_RIDER_ID,
    RABBIT_0_ID,
    behind=demo_seat_behind,
    above=demo_seat_above,
  )
  self.commandable.remove(DEMO_RIDER_ID)
  true
}

///|
fn MobRuntime::render_demo_ride(
  self : MobRuntime,
  renderer : @gltf.GltfRenderer,
) -> Unit {
  for (rider, rabbit) in self.entity_runtime.following() {
    guard rider == DEMO_RIDER_ID && rabbit == RABBIT_0_ID else { continue }
    // Back surface in the animated body pivot's local coordinates.
    renderer.align_to_node(
      rider,
      rabbit,
      9,
      [0.0, 0.125, -0.25],
      pivot_y=RIDER_SEAT_Y,
      pose_child=pose_demo_rider,
    )
  }
}

///|
fn pose_demo_rider(
  back : @ffi.Float32Array,
  nodes : Array[@ffi.Float32Array],
) -> Unit {
  // The rabbit pitches up on push-off and dips at forepaw contact. Reading
  // the blended pose also follows partial hops, pauses and returns to idle.
  let normal = back.values()
  let slope = @math.atan2(normal[6], normal[5])
  let lean = (slope - 20.0 * degree) * 0.85 - 2.0 * degree
  let unit = [1.0, 1.0, 1.0]
  fn rotation(yaw : Double, pitch : Double) -> Array[Double] {
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, pitch)
  }
  fn turn(index : Int32, orientation : Array[Double]) -> Unit {
    let m = nodes[index].values()
    let pivot = [m[12], m[13], m[14]]
    ignore(@camera.mat4_from_trs(nodes[index], pivot, orientation, unit))
  }

  // Both rigid legs share a hip pivot. Offset it along the back normal by
  // half the leg thickness, then tilt the torso about that hip, not the feet.
  let hip = nodes[3].values()[13]
  let radius = hip - RIDER_SEAT_Y
  let offset = [
    0.0,
    RIDER_SEAT_Y + radius * @math.cos(slope) - hip * @math.cos(lean),
    radius * @math.sin(slope) - hip * @math.sin(lean),
  ]
  ignore(@camera.mat4_from_trs(nodes[11], offset, rotation(0.0, lean), unit))
  let tangent = rotation(0.0, slope - lean)
  let splay = 16.0 * degree
  for (leg, yaw) in [(3, splay), (5, -splay)] {
    let foot = rotation(yaw, @math.PI / 2.0)
    turn(leg, @camera.quat_mul(foot, tangent, foot))
  }
  turn(1, rotation(0.0, -0.6 * lean))
  let reach = rotation(0.0, -5.0 * degree - 0.48 * lean)
  turn(7, reach)
  turn(9, reach)
}

///|
fn demo_spawn_base_xz(world : @level.World) -> (Int32, Int32) {
  let (chunk_x, chunk_z) = world.spawn_chunk_xz()
  let base_x = chunk_x * @level.CHUNK_X_SIZE + @player.SPAWN_LOCAL_X
  let base_z = chunk_z * @level.CHUNK_Z_SIZE + @player.SPAWN_LOCAL_Z
  (base_x, base_z)
}

///|
fn demo_position(
  world : @level.World,
  x : Double,
  z : Double,
) -> (Double, Double, Double) {
  let surface_y = @level.surface_height(
    world,
    x.floor().to_int(),
    z.floor().to_int(),
  )
  (x, surface_y.to_double() + 1.0, z)
}

///|
fn default_demo_requests(world : @level.World) -> Array[MobSpawnRequest] {
  let (base_x, base_z) = demo_spawn_base_xz(world)
  let (zombie_0_x, zombie_0_y, zombie_0_z) = demo_position(
    world,
    (base_x + 8).to_double() + 0.5,
    (base_z + 8).to_double() + 0.5,
  )
  let rabbit_yaw = -@math.PI / 2.0
  let (rabbit_x, rabbit_y, rabbit_z) = demo_position(
    world,
    (base_x + 6).to_double() + 0.5,
    (base_z + 1).to_double() - 0.75,
  )
  let (snowman_x, snowman_y, snowman_z) = demo_position(
    world,
    (base_x + 8).to_double() + 5.5,
    (base_z + 8).to_double() + 5.5,
  )
  [
    MobSpawnRequest::new(
      ZOMBIE_0_ID,
      Zombie,
      zombie_0_x,
      zombie_0_y,
      zombie_0_z,
      zombie_spec().scale,
    ),
    MobSpawnRequest::new(
      RABBIT_0_ID,
      Rabbit,
      rabbit_x,
      rabbit_y,
      rabbit_z,
      yaw=rabbit_yaw,
      rabbit_spec().default_scale(RABBIT_0_ID),
    ),
    MobSpawnRequest::new(
      DEMO_RIDER_ID,
      Zombie,
      rabbit_x,
      rabbit_y + demo_seat_above,
      rabbit_z + demo_seat_behind,
      yaw=model_yaw(Mob(Rabbit), rabbit_yaw),
      animation=RIDING_ANIMATION,
      zombie_spec().scale,
    ),
    MobSpawnRequest::new(
      "snowman_0",
      Snowman,
      snowman_x,
      snowman_y,
      snowman_z,
      snowman_spec().scale,
    ),
  ]
}

///|
pub fn MobRuntime::install_default_demo(
  self : MobRuntime,
  world : @level.World,
) -> Unit {
  for request in default_demo_requests(world) {
    ignore(self.spawn(request))
  }
  ignore(self.bind_demo_ride())
}
