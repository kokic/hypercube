///|
fn summon_command(
  mob_runtime : @mob.MobRuntime,
  tokens : Array[StringView],
  position~ : @schema.BlockPos?,
  yaw~ : Double,
) -> Result[String, String] {
  let usage = "Usage: \{tokens[0]} <entity_type> [animation] [sx] [sy] [sz]"
  parse(tokens, usage, s => {
    let name = s.take_string()
    guard @entity.MobKind::from_name(name) is Some(kind) else {
      raise CommandError::UnsupportedMob
    }
    let animation = s.take_string(
      default=Some(@mob.mob_spec(kind).idle_animation),
    )
    let upside_down = animation == "jeb_"
    let animation = if upside_down { "none" } else { animation }

    let scale = [
      s.take_double(default=Some(1)), // scale X
      s.take_double(default=Some(1)), // scale Y
      s.take_double(default=Some(1)), // scale Z
    ]

    guard position is Some(p) else { raise CommandError::NoBlockInSight }
    let request = @mob.MobSpawnRequest::new(
      @env.now().to_string(),
      kind,
      p.x.to_double() + 0.5,
      p.y.to_double() + 1,
      p.z.to_double() + 0.5,
      animation~,
      upside_down~,
      yaw=yaw + @math.PI,
      scale,
    )
    guard mob_runtime.spawn(request) else {
      raise CommandError::DuplicateEntity
    }
    "Summoned \{name} (\{request.id})"
  })
}
