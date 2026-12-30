///|
pub(all) enum HorizontalFacing {
  PosX
  NegX
  PosZ
  NegZ
}

///|
pub let horizontal_directions : ReadOnlyArray[HorizontalFacing] = [PosX, NegX, PosZ, NegZ]

///|
pub fn HorizontalFacing::connection_bit(self : HorizontalFacing) -> UInt32 {
  1U << self.state().reinterpret_as_int()
}

///|
pub fn HorizontalFacing::state(self : HorizontalFacing) -> UInt32 {
  match self {
    PosX => 0
    NegX => 1
    PosZ => 2
    NegZ => 3
  }
}

///|
pub fn HorizontalFacing::face(self : HorizontalFacing) -> @shape.FaceName {
  match self {
    PosX => PosX
    NegX => NegX
    PosZ => PosZ
    NegZ => NegZ
  }
}

///|
pub fn HorizontalFacing::from_face(face : @shape.FaceName) -> HorizontalFacing? {
  match face {
    PosX => Some(PosX)
    NegX => Some(NegX)
    PosZ => Some(PosZ)
    NegZ => Some(NegZ)
    PosY | NegY => None
  }
}

///|
/// Horizontal facing states:
/// 0 => +X, 1 => -X, 2 => +Z, 3 => -Z
pub fn HorizontalFacing::unique_name(base : String, state : UInt32) -> String {
  match state {
    1 => "\{base}:x_neg"
    2 => "\{base}:z_pos"
    3 => "\{base}:z_neg"
    _ => base
  }
}

///|
/// Infer horizontal facing from player X/Z relative to placed block center.
pub fn HorizontalFacing::state_from_player(
  player_pos : Array[Double],
  place_wx : Int32,
  place_wz : Int32,
) -> UInt32 {
  guard player_pos.length() >= 3 else { 0 }
  let bx = place_wx.to_double() + 0.5
  let bz = place_wz.to_double() + 0.5
  let dx = player_pos[0] - bx
  let dz = player_pos[2] - bz
  let direction : HorizontalFacing = if dx.abs() >= dz.abs() {
    if dx >= 0.0 {
      PosX
    } else {
      NegX
    }
  } else if dz >= 0.0 {
    PosZ
  } else {
    NegZ
  }
  direction.state()
}

///|
/// Map a rendered world face to source face under horizontal facing rotation.
pub fn HorizontalFacing::source_face_for_world_face(
  world_face : @shape.FaceName,
  state : UInt32,
) -> @shape.FaceName {
  match state.reinterpret_as_int() {
    0 => world_face
    1 =>
      match world_face {
        @shape.FaceName::PosX => @shape.FaceName::NegX
        @shape.FaceName::NegX => @shape.FaceName::PosX
        @shape.FaceName::PosZ => @shape.FaceName::NegZ
        @shape.FaceName::NegZ => @shape.FaceName::PosZ
        _ => world_face
      }
    2 =>
      match world_face {
        @shape.FaceName::PosX => @shape.FaceName::NegZ
        @shape.FaceName::NegX => @shape.FaceName::PosZ
        @shape.FaceName::PosZ => @shape.FaceName::PosX
        @shape.FaceName::NegZ => @shape.FaceName::NegX
        _ => world_face
      }
    3 =>
      match world_face {
        @shape.FaceName::PosX => @shape.FaceName::PosZ
        @shape.FaceName::NegX => @shape.FaceName::NegZ
        @shape.FaceName::PosZ => @shape.FaceName::NegX
        @shape.FaceName::NegZ => @shape.FaceName::PosX
        _ => world_face
      }
    _ => world_face
  }
}

///|
pub fn HorizontalFacing::face_layer(
  faces : @shape.FaceLayerIndices,
  state : UInt32,
  world_face : @shape.FaceName,
) -> Int32 {
  let source_face = HorizontalFacing::source_face_for_world_face(
    world_face, state,
  )
  match source_face {
    @shape.FaceName::PosX => faces.pos_x
    @shape.FaceName::NegX => faces.neg_x
    @shape.FaceName::PosY => faces.pos_y
    @shape.FaceName::NegY => faces.neg_y
    @shape.FaceName::PosZ => faces.pos_z
    @shape.FaceName::NegZ => faces.neg_z
  }
}

///|
/// Side faces turn with their layer mapping. The two caps keep their layers
/// but have opposite U axes, so their quarter turns have opposite signs.
fn horizontal_cap_uv(face : @shape.FaceName, state : UInt32) -> (Bool, Bool) {
  match (face, state) {
    (PosY | NegY, 1) => (false, true)
    (PosY, 2) | (NegY, 3) => (true, false)
    (NegY, 2) | (PosY, 3) => (true, true)
    _ => (false, false)
  }
}

///|
pub let horizontal_facing_model : @shape.Model = @shape.Model::{
  face_layer: fn(info : @shape.FaceSource, world_face : @shape.FaceName) {
    HorizontalFacing::face_layer(info.faces, info.state, world_face)
  },
  face_box: default_model.face_box,
  uv_rect: fn(info, face) {
    let (_, flip) = horizontal_cap_uv(face, info.state)
    uv_rect_with_flips(flip, flip)
  },
  rotate_uv: fn(info, face) {
    let (rotate, _) = horizontal_cap_uv(face.name, info.state)
    rotate
  },
  double_sided: default_model.double_sided,
  face_visible: default_model.face_visible,
  emit_mesh: default_model.emit_mesh,
  emit_colors: default_model.emit_colors,
}
