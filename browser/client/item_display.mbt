///|
priv enum ItemModelKind {
  BlockModel
  Orientable
  Generated
}

///|
/// The right-hand display acts on centred model coordinates. Translation is
/// in sixteenths of a block; model roll precedes yaw.
fn right_hand_display(
  yaw : Double,
  roll : Double,
  offset : (Double, Double, Double),
  scale : Double,
) -> @ffi.Float32Array {
  let (x, y, z) = offset
  let half_yaw = yaw * @math.PI / 360.0
  let half_roll = roll * @math.PI / 360.0
  let rotation = @camera.quat_mul(
    [0.0, 0.0, 0.0, 1.0],
    [0.0, @math.sin(half_yaw), 0.0, @math.cos(half_yaw)],
    [0.0, 0.0, @math.sin(half_roll), @math.cos(half_roll)],
  )
  // Seat the grip a pixel inward and below the empty fist (10, -5, -14.66).
  // Its depth keeps the near edge of a half slab and the torch shaft in view.
  @camera.mat4_from_trs(
    @camera.mat4_create(),
    [(9.0 + x) / 16.0, (-6.0 + y) / 16.0, (-15.0 + z) / 16.0],
    rotation,
    [scale, scale, scale],
  )
}

///|
fn right_hand_block_display(front_yaw : Double) -> @ffi.Float32Array {
  // The grip is already off-axis to the right. A full 45° turn would put
  // the near corner almost on the right silhouette, hiding the second side.
  right_hand_display(30.0 + front_yaw, 0.0, (0.0, 0.0, 0.0), 0.4)
}

///|
let block_display : @ffi.Float32Array = right_hand_block_display(0.0)

///|
let orientable_display : @ffi.Float32Array = right_hand_block_display(90.0)

///|
/// The generated and handheld parents have identical first-person displays.
let generated_display : @ffi.Float32Array = right_hand_display(
  -90.0, 25.0, (1.13, 3.2, 1.13), 0.68,
)

///|
/// The sword and rod tips are at the sprites' upper right. Positive X
/// must point down the view axis, away from the hand.
let sword_display : @ffi.Float32Array = right_hand_display(
  90.0, 25.0, (1.13, 3.2, 1.13), 0.68,
)

///|
let rod_display : @ffi.Float32Array = right_hand_display(
  90.0, 12.0, (1.13, 3.2, 1.13), 0.82,
)

///|
/// The compass face is already foreshortened in the sprites. Keep its +Z
/// face parallel to the screen so the needle reads in screen coordinates.
let compass_display : @ffi.Float32Array = right_hand_display(
  0.0, 0.0, (0.5, 1.5, 0.0), 0.54,
)

///|
fn ItemModelKind::first_person_transform(
  self : ItemModelKind,
) -> @ffi.Float32Array {
  match self {
    BlockModel => block_display
    Orientable => orientable_display
    Generated => generated_display
  }
}
