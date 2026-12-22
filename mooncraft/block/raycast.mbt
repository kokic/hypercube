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
    guard ray_direction.abs() >= 0.00000001 else {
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
  // A ray starting inside a shape reaches its exit face first.
  let (distance, face) = if near >= 0.0 {
    (near, near_face)
  } else {
    (far, far_face)
  }
  guard distance >= 0.0 && distance <= max_dist else { None }
  Some({ distance, face, })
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
  guard direction[0].abs() >= 0.00000001 ||
    direction[1].abs() >= 0.00000001 ||
    direction[2].abs() >= 0.00000001 else {
    None
  }
  guard lookup_by_internal_id(internal_id) is Some(block) else { None }
  let profile = block.profile()
  let can_raycast = match profile.raycast_mode {
    RaycastMode::Skip => false
    RaycastMode::Bounds => true
    RaycastMode::LiquidBounds => include_liquid
  }
  guard can_raycast else { None }
  let boxes = (profile.raycast_boxes)(block.state)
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
