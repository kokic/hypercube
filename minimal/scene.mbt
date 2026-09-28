///|
/// Edit this function to build the scene. No inventory or item registry is used.
fn create_scene() -> @voxel.World {
  let world = @voxel.World::new()
  let ground : @voxel.Color = { r: 0.30F, g: 0.48F, b: 0.43F, }
  let coral : @voxel.Color = { r: 0.95F, g: 0.38F, b: 0.28F, }
  let gold : @voxel.Color = { r: 0.98F, g: 0.73F, b: 0.25F, }
  let blue : @voxel.Color = { r: 0.32F, g: 0.62F, b: 0.86F, }
  world.fill((-10, -1, -10), (10, 0, 10), Some(ground))
  world.fill((-5, 0, -2), (-2, 4, 1), Some(coral))
  world.fill((2, 0, -2), (5, 4, 1), Some(blue))
  world.fill((-5, 4, -2), (5, 5, 1), Some(gold))
  for step in 0..<4 {
    world.fill((-2, 0, 3 + step), (2, 4 - step, 4 + step), Some(blue))
  }
  world
}
