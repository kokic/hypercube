///|
test "padded sections preserve world coordinates across negative chunk boundaries" {
  for
    (chunk_size, region_size, origin) in [
      (16, 8, (-8, 8, -16)),
      (2, 5, (-3, -1, 1)),
      (1, 1, (0, 0, 0)),
    ] {
    let lookups : Map[(Int32, Int32, Int32), Int32] = Map([])
    let data = @storage.build_padded_region(
      chunk_size,
      region_size,
      origin,
      (0, 0, 0),
      (cx, cy, cz) => {
        let key = (cx, cy, cz)
        lookups[key] = lookups.get(key).unwrap_or(0) + 1
        let cells = []
        for y in 0..<chunk_size {
          for z in 0..<chunk_size {
            for x in 0..<chunk_size {
              cells.push(
                (cx * chunk_size + x, cy * chunk_size + y, cz * chunk_size + z),
              )
            }
          }
        }
        Some(cells)
      },
    )
    let (ox, oy, oz) = origin
    let stride = region_size + 2
    @test.assert_eq(data.length(), stride * stride * stride)
    for y in 0..<stride {
      for z in 0..<stride {
        for x in 0..<stride {
          @test.assert_eq(
            data[(y * stride + z) * stride + x],
            (ox + x - 1, oy + y - 1, oz + z - 1),
          )
        }
      }
    }
    for count in lookups.values() {
      @test.assert_eq(count, 1)
    }
  }
}

///|
test "missing chunks are cached and use the caller's empty value" {
  let lookups : Map[(Int32, Int32, Int32), Int32] = Map([])
  let data = @storage.build_padded_region(2, 2, (0, 0, 0), -1, (cx, cy, cz) => {
    let key = (cx, cy, cz)
    lookups[key] = lookups.get(key).unwrap_or(0) + 1
    guard key == (0, 0, 0) else { None }
    Some(Array::make(8, 7))
  })
  @test.assert_eq(data.filter(value => value == 7).length(), 8)
  @test.assert_eq(data.filter(value => value == -1).length(), 56)
  @test.assert_eq(lookups.length(), 27)
  for count in lookups.values() {
    @test.assert_eq(count, 1)
  }
}
