///|
extern "js" fn log_gltf_error(message : String) -> Unit =
  #| (message) => console.error(`[gltf] ${message}`)

///|
pub fn GltfRenderer::add_entity(
  self : GltfRenderer,
  config : GltfEntityConfig,
) -> Unit {
  let model = absolute_asset_url(config.url)
  let motion = config.motion_url.map(absolute_asset_url)
  let key = (model, motion)
  let entity = PendingGltfEntity::new(config)
  match self.assets.get(key) {
    Some(Ready(asset)) => self.create_instance(entity, asset)
    Some(Loading(pending)) => pending.push(entity)
    Some(Failed) => ()
    None => {
      let pending = [entity]
      self.assets[key] = Loading(pending)
      fn fail(message : String) -> Unit {
        self.assets[key] = Failed
        log_gltf_error("failed to load \{model}: \{message}")
      }
      self.load_document(
        model,
        build => {
          fn complete(motion_build : GltfAssetBuild?) -> Unit {
            guard !self.gpu.is_disposed() else { return }
            let asset = build.complete(motion_build) catch {
              error => {
                fail("\{motion.unwrap_or(model)}: \{error}")
                return
              }
            }
            self.assets[key] = Ready(asset)
            pending.each(entity => self.create_instance(entity, asset))
          }
          match motion {
            None => complete(None)
            Some(url) =>
              self.load_document(url, source => complete(Some(source)), fail)
          }
        },
        fail,
      )
    }
  }
}

///|
fn GltfRenderer::load_document(
  self : GltfRenderer,
  url : String,
  on_load : (GltfAssetBuild) -> Unit,
  on_error : (String) -> Unit,
) -> Unit {
  fetch_array_buffer(
    url,
    buffer => {
      let (json_text, glb_bin) = decode_glb_or_json_text(buffer) catch {
        error => {
          on_error(error.message())
          return
        }
      }
      let root = @json.parse(json_text) catch {
        error => {
          on_error(error.to_string())
          return
        }
      }
      load_gltf_buffers(
        url,
        root,
        glb_bin,
        buffers => on_load({ renderer: self, url, root, buffers, }),
        on_error,
      )
    },
    on_error,
  )
}
