///|
/// Whether any block cell overlapping the player body satisfies `matches`.
fn player_body_overlaps(
  position : Array[Double],
  entity_height : Double,
  entity_radius : Double,
  matches : (Int32, Int32, Int32) -> Bool,
) -> Bool {
  let min_x = (position[0] - entity_radius).floor().to_int()
  let max_x = (position[0] + entity_radius).floor().to_int()
  let min_y = position[1].floor().to_int()
  let max_y = (position[1] + entity_height * 0.85).floor().to_int()
  let min_z = (position[2] - entity_radius).floor().to_int()
  let max_z = (position[2] + entity_radius).floor().to_int()
  for wx in min_x..<=max_x {
    for wy in min_y..<=max_y {
      for wz in min_z..<=max_z {
        if matches(wx, wy, wz) {
          return true
        }
      }
    }
  }
  false
}

///|
fn PlayerCollider::in_water(
  self : PlayerCollider,
  position : Array[Double],
) -> Bool {
  let (min_x, max_x) = self.span(position, 0)
  let (min_y, max_y) = self.span(position, 1)
  let (min_z, max_z) = self.span(position, 2)
  for wx in min_x.floor().to_int()..<max_x.ceil().to_int() {
    for wy in min_y.floor().to_int()..<max_y.ceil().to_int() {
      for wz in min_z.floor().to_int()..<max_z.ceil().to_int() {
        if @level.is_water_at(self.chunk_map, self.size, wx, wy, wz) {
          return true
        }
      }
    }
  }
  false
}

///|
fn is_player_in_lava(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  px : Double,
  py : Double,
  pz : Double,
  entity_height : Double,
  entity_radius : Double,
) -> Bool {
  player_body_overlaps([px, py, pz], entity_height, entity_radius, (wx, wy, wz) => {
    @level.is_lava_at(chunk_map, size, wx, wy, wz)
  })
}

///|
fn is_player_touching_cactus(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  px : Double,
  py : Double,
  pz : Double,
  entity_height : Double,
  entity_radius : Double,
) -> Bool {
  player_body_overlaps([px, py, pz], entity_height, entity_radius, (wx, wy, wz) => {
    @level.is_cactus_at(chunk_map, size, wx, wy, wz)
  })
}

///|
/// Resolve hazards at the final pose, including any change in headroom.
fn PlayerRuntime::collect_vitals_context(
  self : PlayerRuntime,
  game_mode : String,
  motion : PlayerMotion,
) -> VitalsContext {
  let px = self.position[0]
  let py = self.position[1]
  let pz = self.position[2]
  let height = self.body_height()
  {
    game_mode,
    pace: motion.pace,
    jumped: motion.jumped,
    on_ground: motion.on_ground,
    fall_distance: motion.fall_start_y.map_or(0.0, start_y => start_y - py),
    head_in_water: @level.is_water_at(
      self.chunk_map,
      self.chunk_size,
      px.floor().to_int(),
      (py + self.eye_height()).floor().to_int(),
      pz.floor().to_int(),
    ),
    in_lava: is_player_in_lava(
      self.chunk_map, self.chunk_size, px, py, pz, height, self.entity_radius,
    ),
    on_cactus: is_player_touching_cactus(
      self.chunk_map, self.chunk_size, px, py, pz, height, self.entity_radius,
    ),
    below_world: py < self.world_min_y.to_double(),
  }
}
