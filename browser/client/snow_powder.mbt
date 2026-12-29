///|
let snow_powder_clips : (String, String?) = {
  let spec = @mob.snowman_spec()
  (spec.walk_animation, spec.arrival_animation)
}

///|
priv enum SnowPowderCue {
  RightStep
  LeftStep
  LeftLift
  RightLift
}

///|
fn SnowPowderCue::release(
  self : SnowPowderCue,
  model : @ffi.Float32Array,
  nodes : Array[@ffi.Float32Array],
) -> Unit {
  // Mesh-local outer sole edges and distal forearm faces. The feet have
  // different pivots, and the forearms are siblings of the upper arms.
  let (node, side, x, y, z) = match self {
    RightStep => (12, 1.0, 0.31875, -0.46125, 0.0)
    LeftStep => (9, -1.0, -0.63125, 0.03875, -0.3125)
    LeftLift => (3, -1.0, -0.125, -1.03125, 0.0)
    RightLift => (4, 1.0, 0.15625, -1.0, 0.0625)
  }
  let world = @camera.mat4_mul(@camera.mat4_create(), model, nodes[node])
  let m = model.values()
  let step = self is RightStep || self is LeftStep
  let count = if step { 5 } else { 11 }
  let span = (count - 1).to_double()
  for i in 0..<count {
    let fan = i.to_double() / span - 0.5
    let lift = (i * 3 % count).to_double() / span
    let speed = (i * 7 % count).to_double() / span
    let spread = if step { 0.0 } else { side * (lift - 0.5) * 0.28 }
    let point = [x + spread, y, z + fan * 0.32]
    ignore(@camera.transform_point(point, world, point))
    let (vx, vy, vz, gravity, lifetime, size) = if step {
      (
        side * (0.35 + 0.44 * speed),
        0.28 + 0.32 * lift,
        0.36 + 0.64 * fan,
        4.0,
        0.2 + 0.11 * lift,
        0.048 + 0.028 * speed,
      )
    } else {
      (
        side * (0.82 + 1.08 * speed),
        0.1 + 0.94 * lift,
        1.6 * fan - 0.24,
        4.8,
        0.34 + 0.18 * lift,
        0.065 + 0.054 * (1.0 - speed),
      )
    }
    // Inherit the pose at release, not the subsequent movement of the mob.
    emit_particle(
      point[0],
      point[1],
      point[2],
      m[0] * vx + m[4] * vy + m[8] * vz,
      m[1] * vx + m[5] * vy + m[9] * vz,
      m[2] * vx + m[6] * vy + m[10] * vz,
      gravity,
      lifetime,
      size,
      match i % 3 {
        0 => 0xD1E9FA
        1 => 0xFAFDFF
        _ => 0xE7F6FF
      },
    )
  }
}

///|
fn emit_snow_powder(
  clip : String,
  previous : Float,
  current : Float,
  model : @ffi.Float32Array,
  nodes : Array[@ffi.Float32Array],
) -> Unit {
  let (walk, arrival) = snow_powder_clips
  if clip == walk {
    if crossed_pose_marker(previous, current, 0.09F) {
      SnowPowderCue::RightStep.release(model, nodes)
    }
    if crossed_pose_marker(previous, current, 0.69F) {
      SnowPowderCue::LeftStep.release(model, nodes)
    }
  } else if arrival is Some(name) && clip == name && previous < current {
    if crossed_pose_marker(previous, current, 0.66F) {
      SnowPowderCue::LeftLift.release(model, nodes)
    }
    if crossed_pose_marker(previous, current, 0.77F) {
      SnowPowderCue::RightLift.release(model, nodes)
    }
  }
}
