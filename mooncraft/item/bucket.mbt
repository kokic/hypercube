///|
const EMPTY_BUCKET : @schema.UniqueID = "bucket"

///|
let bucket_liquids : Array[@schema.UniqueID] = ["water", "lava"]

///|
fn filled_bucket_name(liquid : @schema.UniqueID) -> @schema.UniqueID {
  liquid + "_bucket"
}

///|
fn filled_bucket(liquid : @schema.UniqueID) -> Item {
  let name = filled_bucket_name(liquid)
  let profile : ItemProfile = {
    ..generic_profile,
    use_on_action: (_stack, x, y, z, face, _click) => {
      let (dx, dy, dz) = face.normal()
      ReplaceBlock(
        wx=x + dx,
        wy=y + dy,
        wz=z + dz,
        expected=Exact(@schema.AIR_NAME),
        block=liquid,
        held_item=Some(EMPTY_BUCKET),
        require_above_air=false,
      )
    },
  }
  Item::create(name, "item/" + name, profile~)
}

///|
fn bucket_items() -> Array[Item] {
  let empty = Item::create(EMPTY_BUCKET, "item/" + EMPTY_BUCKET, profile={
    ..generic_profile,
    include_liquid: true,
    use_on_action: (_stack, x, y, z, _face, _click) => {
      Batch(
        bucket_liquids.map(liquid => {
          ReplaceBlock(
            wx=x,
            wy=y,
            wz=z,
            expected=Exact(liquid),
            block=@schema.AIR_NAME,
            held_item=Some(filled_bucket_name(liquid)),
            require_above_air=false,
          )
        }),
      )
    },
  })
  [empty, ..bucket_liquids.map(filled_bucket)]
}
