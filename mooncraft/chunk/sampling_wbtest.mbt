///|
test "section sampling includes adjacent chunks and missing cells are air" {
  let world = @level.World::new(seed=1U, world_type=Flat)
  let stone = @block.lookup_by_name("stone").unwrap().internal_id()
  let water = @block.lookup_by_name("water").unwrap().internal_id()
  let runtime = ChunkRuntime::new(
    world,
    Array::make(4096, stone),
    render_distance=0,
  )
  runtime.chunk_map.clear()
  runtime.chunk_map[@level.chunk_key_by_chunk_xyz(-1, 0, 0)] = Array::make(
    4096, stone,
  )
  runtime.chunk_map[@level.chunk_key_by_chunk_xyz(0, 0, 0)] = Array::make(
    4096, water,
  )
  let section : ChunkSection = {
    chunk_key: @level.chunk_key_by_chunk_xyz(-1, 0, 0),
    x: 1,
    y: 0,
    z: 0,
  }
  let data = runtime.section_data(section)
  let stride = runtime.section_size + 2
  @test.assert_eq(data.length(), stride * stride * stride)
  for y in 0..<stride {
    for z in 0..<stride {
      for x in 0..<stride {
        let expected = if y == 0 || z == 0 {
          @schema.AIR_ID
        } else if x == stride - 1 {
          water
        } else {
          stone
        }
        @test.assert_eq(data[(y * stride + z) * stride + x], expected)
      }
    }
  }
}
