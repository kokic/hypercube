///|
priv struct HeadRig {
  head : String
  parent : String?
  siblings : Array[String]
  neck : Array[Double]
  eyes : Array[Double]
  yaw_limit : Double
  pitch_limit : Double
  duration : Double
}

///|
const GLANCE_RANGE : Double = 6.0

///|
let degree : Double = @math.PI / 180.0

///|
// These four joints are siblings, not a hierarchy. The ear translations
// already include the idle clip's head tilt and independent ear flicks.
let rabbit_head : HeadRig = {
  head: "head",
  parent: None,
  siblings: ["earRight", "earLeft", "nose"],
  neck: [0.0, 0.0, 0.0],
  eyes: [0.0, 0.1875, -0.3125],
  yaw_limit: 24.0 * degree,
  pitch_limit: 15.0 * degree,
  duration: 1.45,
}

///|
// The snowman's mesh is authored in body space. Its node origin is at
// ground level; rotate around the animated base of the head instead.
let snowman_head : HeadRig = {
  head: "head-on",
  parent: Some("body"),
  siblings: [],
  neck: [0.0, 1.96875, -0.1875],
  eyes: [0.0, 2.3125, -0.4375],
  yaw_limit: 28.0 * degree,
  pitch_limit: 17.0 * degree,
  duration: 1.95,
}

///|
priv struct HeadTurn {
  yaw : Double
  pitch : Double
}

///|
priv enum Attention {
  Ready
  Watching(HeadTurn, Double)
  Releasing(HeadTurn, Double)
  Resting(Double)
}

///|
priv struct Glance {
  rig : HeadRig
  mut attention : Attention
}

///|
fn Glance::for_mob(kind : @entity.MobKind) -> Glance? {
  let rig = match kind {
    Rabbit => rabbit_head
    Snowman => snowman_head
    Zombie | Moonbit | Woodhen | Rockshell => return None
  }
  Some({ rig, attention: Ready, })
}

///|
fn HeadRig::target(
  self : HeadRig,
  model : @ffi.Float32Array,
  origin : Array[Double],
  eye : FixedArray[Double],
  chunks : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
) -> HeadTurn? {
  let dx = eye[0] - origin[0]
  let dy = eye[1] - origin[1]
  let dz = eye[2] - origin[2]
  let horizontal = dx * dx + dz * dz
  let distance = horizontal + dy * dy
  guard distance <= GLANCE_RANGE * GLANCE_RANGE && horizontal > 0.04 else {
    return None
  }
  // The model matrix already includes the renderer's half turn. Project
  // onto its axes, removing scale before measuring the forward cone.
  let m = model.values()
  let forward = -(m[8] * dx + m[10] * dz)
  let depth = m[8] * m[8] + m[10] * m[10]
  let width = m[0] * m[0] + m[2] * m[2]
  guard m[5] > 0.0 &&
    width > 0.0 &&
    forward > 0.0 &&
    forward * forward >= 0.25 * horizontal * depth else {
    return None
  }
  guard @level.raycast_blocks(
      chunks,
      size,
      eye,
      [-dx, -dy, -dz],
      distance.sqrt(),
      @schema.AIR_ID,
      false,
    )
    is Clear else {
    return None
  }
  let side = -(m[0] * dx + m[2] * dz) / width
  let front = forward / depth
  let yaw = @math.atan2(side, front)
  let pitch = @math.atan2(dy / m[5], (side * side + front * front).sqrt())
  Some({
    yaw: yaw.clamp(min=-self.yaw_limit, max=self.yaw_limit),
    pitch: pitch.clamp(min=-self.pitch_limit, max=self.pitch_limit),
  })
}

///|
fn Glance::advance(
  self : Glance,
  delta : Double,
  target : () -> HeadTurn?,
) -> (HeadTurn, Double)? {
  let rise = 0.32
  let (turn, weight) = match self.attention {
    Resting(left) => {
      self.attention = if left > delta { Resting(left - delta) } else { Ready }
      return None
    }
    Releasing(last, weight) => {
      let next = weight - delta / 0.42
      if next <= 0.0 {
        self.attention = Resting(2.6)
        return None
      }
      self.attention = Releasing(last, next)
      (last, next)
    }
    Ready => {
      guard target() is Some(turn) else { return None }
      self.attention = Watching(turn, delta)
      (turn, (delta / rise).min(1.0))
    }
    Watching(last, elapsed) =>
      if elapsed < self.rig.duration && target() is Some(goal) {
        let t = 1.0 - @math.exp(-10.0 * delta)
        let turn : HeadTurn = {
          yaw: last.yaw + (goal.yaw - last.yaw) * t,
          pitch: last.pitch + (goal.pitch - last.pitch) * t,
        }
        self.attention = Watching(turn, elapsed + delta)
        (turn, ((elapsed + delta) / rise).min(1.0))
      } else {
        let weight = (elapsed / rise).min(1.0)
        self.attention = Releasing(last, weight)
        (last, weight)
      }
  }
  Some((turn, weight * weight * (3.0 - 2.0 * weight)))
}

///|
fn HeadTurn::correction(
  self : HeadTurn,
  head : @ffi.Float32Array,
  weight : Double,
) -> Array[Double] {
  let m = head.values()
  let yaw = @math.atan2(m[8], m[10])
  let pitch = @math.atan2(-m[9], (m[8] * m[8] + m[10] * m[10]).sqrt())
  fn aim(yaw : Double, pitch : Double) -> Array[Double] {
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, pitch)
  }
  // Steer the sampled forward direction, retaining roll and a little of
  // the idle scanning motion instead of adding two full head turns.
  let t = 0.85 * weight
  let next = aim(yaw + (self.yaw - yaw) * t, pitch + (self.pitch - pitch) * t)
  let q = aim(yaw, pitch)
  @camera.quat_mul(next, next, [-q[0], -q[1], -q[2], q[3]])
}

///|
pub fn MobRuntime::pose_glance(
  self : MobRuntime,
  id : String,
  loop_clip : String?,
  model : @ffi.Float32Array,
  pose : @gltf.GltfPose,
  delta : Double,
  eye : FixedArray[Double],
  chunks : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
) -> Unit {
  guard self.commandable.get(id) is Some(orders) &&
    orders.glance is Some(glance) else {
    return
  }
  guard orders.rest is Named(idle) &&
    loop_clip == Some(idle) &&
    !self.is_moving(id) else {
    glance.attention = Ready
    return
  }
  let rig = glance.rig
  let m = model.values()
  if glance.attention is Ready {
    // Both idle rigs keep the eyes within one model unit of the root in XZ.
    // Expand the broad phase by the scaled axes, including stretched summons.
    if (m[12] - eye[0]).abs() > GLANCE_RANGE + m[0].abs() + m[8].abs() ||
      (m[14] - eye[2]).abs() > GLANCE_RANGE + m[2].abs() + m[10].abs() {
      return
    }
  }
  guard pose.local_matrix(rig.head) is Some(head) else { return }
  guard glance.advance(delta, () => {
      let origin = @camera.transform_point([0.0, 0.0, 0.0], head, rig.eyes)
      if rig.parent is Some(parent) && pose.local_matrix(parent) is Some(body) {
        ignore(@camera.transform_point(origin, body, origin))
      }
      ignore(@camera.transform_point(origin, model, origin))
      guard rig.target(model, origin, eye, chunks, size) is Some(goal) else {
        return None
      }
      // The fourfold rabbit's ear tips sweep back towards the rider's hands.
      if id == RABBIT_0_ID {
        Some({ ..goal, pitch: goal.pitch.min(8.0 * degree), })
      } else {
        Some(goal)
      }
    })
    is Some((turn, weight)) else {
    return
  }
  let pivot = @camera.transform_point([0.0, 0.0, 0.0], head, rig.neck)
  let offset = turn.correction(head, weight)
  pose.rotate_about(rig.head, rig.siblings, pivot, offset)
}
