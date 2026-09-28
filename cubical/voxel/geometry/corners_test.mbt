///|
test "unit box and cube corners agree and retain clockwise winding" {
  for face in @geometry.faces {
    let corners = face.corners_at(-17, 3, 16)
    @test.assert_eq(
      corners,
      face.corners_at(
        -17,
        3,
        16,
        custom_box=Some(((0.0F, 0.0F, 0.0F), (1.0F, 1.0F, 1.0F))),
      ),
    )
    let ((ax, ay, az), (bx, by, bz), (cx, cy, cz), _) = corners
    let ux = bx - ax
    let uy = by - ay
    let uz = bz - az
    let vx = cx - ax
    let vy = cy - ay
    let vz = cz - az
    let (nx, ny, nz) = face.normal
    let dot = (uy * vz - uz * vy) * Float::from_int(nx) +
      (uz * vx - ux * vz) * Float::from_int(ny) +
      (ux * vy - uy * vx) * Float::from_int(nz)
    assert_true(dot < 0.0F)
  }
}

///|
test "half-height box keeps its local shape after translation" {
  let top = @geometry.faces[2]
  let (a, b, c, d) = top.corners_at(
    2,
    -3,
    4,
    custom_box=Some(((0.0F, 0.0F, 0.0F), (1.0F, 0.5F, 1.0F))),
  )
  for (x, y, z) in [a, b, c, d] {
    @test.assert_eq(y, -2.5F)
    assert_true(x >= 2.0F && x <= 3.0F && z >= 4.0F && z <= 5.0F)
  }
}

///|
test "changed corner affects face neighbors but not diagonal chunks" {
  let address = @geometry.BlockAddress::new(16, -16, 0, 15)
  let affected = address.affected_chunks(16)
  @test.assert_eq(affected.length(), 4)
  for expected in [(-1, 0, 0), (-2, 0, 0), (-1, -1, 0), (-1, 0, 1)] {
    assert_true(affected.contains(expected))
  }
  @test.assert_eq(
    @geometry.BlockAddress::new(16, 3, 3, 3).affected_chunks(16).length(),
    1,
  )
  @test.assert_eq(
    @geometry.BlockAddress::new(1, 0, 0, 0).affected_chunks(1).length(),
    7,
  )
}
