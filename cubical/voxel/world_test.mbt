///|
test "worlds are independent and repeated writes do not rebuild" {
  let world = @voxel.World::new()
  let other = @voxel.World::new()
  let red : @voxel.Color = { r: 1.0F, g: 0.0F, b: 0.0F, }
  assert_true(world.set_block(-1, -17, 16, Some(red)))
  @test.assert_eq(world.get_block(-1, -17, 16), Some(red))
  @test.assert_eq(other.get_block(-1, -17, 16), None)
  let meshes = world.take_mesh_updates()
  @test.assert_eq(meshes.length(), 1)
  @test.assert_eq(meshes[0].count, 36)
  assert_true(!world.set_block(-1, -17, 16, Some(red)))
  @test.assert_eq(world.take_mesh_updates().length(), 0)
  assert_true(world.set_block(-1, -17, 16, None))
  @test.assert_eq(world.take_mesh_updates()[0].count, 0)
}

///|
test "adjacent cubes hide shared faces across each chunk boundary" {
  let red : @voxel.Color = { r: 1.0F, g: 0.0F, b: 0.0F, }
  for
    (x, y, z, dx, dy, dz) in [
      (15, 0, 0, 1, 0, 0),
      (-1, 0, 0, 1, 0, 0),
      (0, 15, 0, 0, 1, 0),
      (0, -1, 0, 0, 1, 0),
      (0, 0, 15, 0, 0, 1),
      (0, 0, -1, 0, 0, 1),
    ] {
    let world = @voxel.World::new()
    ignore(world.set_block(x, y, z, Some(red)))
    ignore(world.take_mesh_updates())
    ignore(world.set_block(x + dx, y + dy, z + dz, Some(red)))
    let meshes = world.take_mesh_updates()
    @test.assert_eq(meshes.length(), 2)
    for mesh in meshes {
      @test.assert_eq(mesh.count, 30)
    }
    ignore(world.set_block(x + dx, y + dy, z + dz, None))
    let removed = world.take_mesh_updates()
    @test.assert_eq(removed.length(), 2)
    @test.assert_eq(removed[0].count + removed[1].count, 36)
  }
}

///|
test "filled cube emits only outer faces and color changes replace the mesh" {
  let world = @voxel.World::new()
  let red : @voxel.Color = { r: 1.0F, g: 0.0F, b: 0.0F, }
  let blue : @voxel.Color = { r: 0.0F, g: 0.0F, b: 1.0F, }
  world.fill((0, 0, 0), (2, 2, 2), Some(red))
  let mesh = world.take_mesh_updates()[0]
  @test.assert_eq(mesh.count, 24 * 6)
  @test.assert_eq(mesh.positions.length(), mesh.count * 3)
  @test.assert_eq(mesh.colors.length(), mesh.count * 3)
  @test.assert_eq(mesh.normals.length(), mesh.count * 3)
  ignore(world.set_block(0, 0, 0, Some(blue)))
  let changed = world.take_mesh_updates()[0]
  @test.assert_eq(changed.count, mesh.count)
  assert_true(changed.colors != mesh.colors)
  world.fill((0, 0, 0), (2, 2, 2), None)
  @test.assert_eq(world.take_mesh_updates()[0].count, 0)
}
