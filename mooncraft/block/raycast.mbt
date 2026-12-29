///|
/// First surface reached by a ray. Distance is in world units for a unit direction.
pub struct RayHit {
  distance : Double
  face : @shape.FaceName
}

///|
fn raycast_box(
  origin : Array[Double],
  direction : Array[Double],
  wx : Int32,
  wy : Int32,
  wz : Int32,
  box : @shape.Box,
  max_dist : Double,
) -> RayHit? {
  let position = [wx, wy, wz]
  let (near, far, near_face, far_face) = for axis = 0, near = -@double.infinity, far = @double.infinity, near_face = @shape.FaceName::NegX, far_face = @shape.FaceName::PosX; axis <
                                            3; {
    let min = position[axis].to_double() + box.min[axis].to_double()
    let max = position[axis].to_double() + box.max[axis].to_double()
    let ray_origin = origin[axis]
    let ray_direction = direction[axis]
    guard ray_direction != 0.0 else {
      guard ray_origin >= min && ray_origin <= max else { return None }
      continue axis + 1, near, far, near_face, far_face
    }
    let (min_face, max_face) = match axis {
      0 => (@shape.FaceName::NegX, @shape.FaceName::PosX)
      1 => (@shape.FaceName::NegY, @shape.FaceName::PosY)
      _ => (@shape.FaceName::NegZ, @shape.FaceName::PosZ)
    }
    let (entry, exit, entry_face, exit_face) = if ray_direction > 0.0 {
      (
        (min - ray_origin) / ray_direction,
        (max - ray_origin) / ray_direction,
        min_face,
        max_face,
      )
    } else {
      (
        (max - ray_origin) / ray_direction,
        (min - ray_origin) / ray_direction,
        max_face,
        min_face,
      )
    }
    let (next_near, next_near_face) = if entry > near {
      (entry, entry_face)
    } else {
      (near, near_face)
    }
    let (next_far, next_far_face) = if exit < far {
      (exit, exit_face)
    } else {
      (far, far_face)
    }
    guard next_near <= next_far else { return None }
    continue axis + 1, next_near, next_far, next_near_face, next_far_face
  } nobreak {
    (near, far, near_face, far_face)
  }
  // At a grid corner the ray can touch a side cell without entering it.
  // A planar primitive instead has both limits on the same axis.
  guard near < far || near_face.axis_index() == far_face.axis_index() else {
    None
  }
  // Only a ray starting inside the box should pick its exit, not one
  // already on the surface and moving away from it.
  let (distance, face) = if near >= 0.0 {
    (near, near_face)
  } else {
    guard far > 0.0 else { return None }
    (far, far_face)
  }
  guard distance.is_finite() && distance <= max_dist else { None }
  Some({ distance, face, })
}

///|
pub fn Block::raycast_boxes(
  self : Block,
  include_liquid : Bool,
) -> Array[@shape.Box] {
  let profile = self.profile()
  match profile.raycast_mode {
    Skip => []
    LiquidBounds if !include_liquid => []
    _ => (profile.raycast_boxes)(self.state)
  }
}

///|
/// Find the nearest actual surface of a block, respecting liquid selection and reach.
/// The caller supplies a unit direction when max_dist represents world distance.
pub fn raycast_hit(
  internal_id : @schema.InternalID,
  origin : Array[Double],
  direction : Array[Double],
  wx : Int32,
  wy : Int32,
  wz : Int32,
  include_liquid : Bool,
  max_dist~ : Double = @double.infinity,
) -> RayHit? {
  guard origin.length() >= 3 && direction.length() >= 3 && max_dist >= 0.0 else {
    None
  }
  guard direction[0] != 0.0 || direction[1] != 0.0 || direction[2] != 0.0 else {
    None
  }
  guard lookup_by_internal_id(internal_id) is Some(block) else { None }
  let boxes = block.raycast_boxes(include_liquid)
  for index = 0, closest = (None : RayHit?); index < boxes.length(); {
    guard raycast_box(origin, direction, wx, wy, wz, boxes[index], max_dist)
      is Some(hit) else {
      continue index + 1, closest
    }
    let next = if closest.map_or(true, previous => {
        hit.distance < previous.distance
      }) {
      Some(hit)
    } else {
      closest
    }
    continue index + 1, next
  } nobreak {
    closest
  }
}

///|
/// Test whether a ray can target the block's profile-defined bounds.
pub fn raycast_intersects(
  internal_id : @schema.InternalID,
  origin : Array[Double],
  direction : Array[Double],
  wx : Int32,
  wy : Int32,
  wz : Int32,
  include_liquid : Bool,
) -> Bool {
  raycast_hit(internal_id, origin, direction, wx, wy, wz, include_liquid)
  is Some(_)
}
