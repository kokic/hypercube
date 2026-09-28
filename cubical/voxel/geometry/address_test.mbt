///|
test "negative coordinates round-trip through chunk and local coordinates" {
  for coordinate in [-33, -32, -17, -16, -1, 0, 15, 16, 31, 32] {
    let address = @geometry.BlockAddress::new(
      16, coordinate, coordinate, coordinate,
    )
    @test.assert_eq(address.cx * 16 + address.x, coordinate)
    @test.assert_eq(address.cy * 16 + address.y, coordinate)
    @test.assert_eq(address.cz * 16 + address.z, coordinate)
    assert_true(address.x >= 0 && address.x < 16)
    @test.assert_eq(
      address.index(16),
      (address.y * 16 + address.z) * 16 + address.x,
    )
  }
}
