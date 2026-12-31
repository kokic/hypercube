///|
fn crossed_pose_marker(
  previous : Float,
  current : Float,
  marker : Float,
) -> Bool {
  if previous > current {
    previous < marker || marker <= current
  } else {
    previous < marker && marker <= current
  }
}

///|
/// Publish camera, mesh, particle and GLTF rendering APIs.
fn register_render_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcCameraFromYawPitch", @camera.camera_from_yaw_pitch)
  @ffi.cast_global_set("mcUpVector", @camera.up_vector)

  clear_particles()
  @ffi.cast_global_set("mcEmitParticle", emit_particle)
  @ffi.cast_global_set("mcParticleFrame", particle_frame)
  @ffi.cast_global_set("mcClearParticles", clear_particles)
  @ffi.cast_global_set("mcBlocks", @block.render_registry)

  @ffi.cast_global_set(
    "mcGetRenderBlockByInternalId", @block.get_render_block_by_internal_id,
  )
  @ffi.cast_global_set("mcBuildUiItemMesh", @ui.build_ui_item_mesh)
  let hand = FirstPersonRenderer::new()
  let sprite_textures : Array[String] = [..@item.sprite_textures]
  for block in @block.blocks {
    if block.category is Block && block.item_sprite() is Some(texture) {
      sprite_textures.push(texture)
    }
  }
  @ffi.cast_global_set("mcSetHeldSprite", (
    name : String,
    rgba,
    first,
    stride,
    width,
    height,
    layer,
  ) => {
    guard sprite_textures.contains(name) else { return }
    hand.sprites[name] = {
      model: Generated,
      mesh: build_held_sprite(rgba, first, stride, width, height, layer),
      shader: "world",
      blend: false,
    }
  })
  @ffi.cast_global_set("mcFirstPersonFrame", (
    scene,
    delta,
    aspect,
    draw_arm,
    draw_item,
  ) => hand.frame(game, scene, delta, aspect, draw_arm, draw_item))
  @ffi.cast_global_set("mcRenderDroppedItems", (
    camera,
    fog_far,
    sample_light,
    draw,
  ) => {
    game.render_dropped_items(hand, camera, fog_far, sample_light, draw)
    game.render_skiff(camera, sample_light, draw)
    game.render_arrows(camera, fog_far, sample_light, draw)
    if game.bobber() is Some(bobber) {
      bobber.render(camera, sample_light, draw)
    }
  })
  @ffi.cast_global_set("mcMeshFloats", (values : Array[Float]) => {
    let buffer = @ffi.Float32Array::new(values.length())
    let data = buffer.as_array()
    for i, value in values {
      data[i] = value.to_double()
    }
    buffer
  })
  @ffi.cast_global_set("mcLoadBlockGltfModels", (on_done : (String) -> Unit) => {
    @gltf.load_block_gltf_models(@block.block_gltf_specs(), on_done)
  })
  @ffi.cast_global_set("mcCreateGltfRenderer", (gpu, configs, sample_light) => {
    SceneRenderer::new(@gltf.create_gltf_renderer(gpu, configs, sample_light~))
  })
  let rabbit_hop = @mob.rabbit_spec().walk_animation
  @ffi.cast_global_set("mcUpdateGltfRenderer", (renderer, delta) => {
    let eye = game.player_eye()
    let chunks = game.chunk_runtime
    @gltf.update_gltf_renderer(
      renderer,
      delta,
      paused=id => game.mob_runtime.stride_paused(id),
      adjust_pose=(id, loop_clip, model, pose) => {
        game.mob_runtime.pose_glance(
          id,
          loop_clip,
          model,
          pose,
          delta,
          eye,
          chunks.chunk_map,
          chunks.chunk_size,
        )
      },
      on_pose=(id, clip, previous, current, model, nodes) => {
        if clip == rabbit_hop {
          if crossed_pose_marker(previous, current, 0.425F) &&
            game.mob_runtime.is_moving(id) {
            game.emit_rabbit_dust(model, nodes)
          }
        } else {
          emit_snow_powder(clip, previous, current, model, nodes)
        }
      },
    )
  })
  @ffi.cast_global_set("mcRenderGltfRenderer", (
    scene : SceneRenderer,
    show_local_player : Bool,
    view,
    view_projection,
    camera_position : FixedArray[Double],
    fog_color : FixedArray[Double],
    fog_near,
    fog_far,
    submit_blend,
    draw_item,
  ) => {
    let cutouts = if show_local_player {
      scene.prepare_player(game, hand, camera_position, draw_item)
    } else {
      []
    }
    @gltf.render_gltf_renderer(
      scene.entities,
      view,
      view_projection,
      Array::from_fixed_array(camera_position),
      Array::from_fixed_array(fog_color),
      fog_near,
      fog_far,
      cutouts~,
      submit_blend~,
    )
  })
  @ffi.cast_global_set("mcGltfSetAnimation", @gltf.gltf_set_animation)
  @ffi.cast_global_set("mcGltfSetTexture", @gltf.gltf_set_texture)
  @ffi.cast_global_set("mcGltfSetRotation", @gltf.gltf_set_rotation)
  @ffi.cast_global_set("mcGltfSetYaw", @gltf.gltf_set_yaw)
  @ffi.cast_global_set("mcGltfSetScale", @gltf.gltf_set_scale)
  @ffi.cast_global_set("mcGltfLookAtXz", @gltf.gltf_look_at_xz)
  @ffi.cast_global_set("mcGltfLookAtXyz", @gltf.gltf_look_at_xyz)
  @ffi.cast_global_set("mcGltfEntityIds", @gltf.gltf_entity_ids)
  @ffi.cast_global_set("mcGltfEntityCount", @gltf.gltf_entity_count)
}
