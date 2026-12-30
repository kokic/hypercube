///|
/// Errors raised while parsing glTF assets.
///
/// Each variant carries the payload needed to report the failure:
/// - `InvalidGlb` — the GLB container has a bad magic, version, or missing JSON
///   chunk (the message describes the exact problem).
/// - `InvalidIndices` — an index stream cannot address the primitive safely.
/// - `UnsupportedAccessorType` — a glTF accessor `type` string is not
///   SCALAR/VEC2/VEC3/VEC4.
/// - `UnsupportedComponentType` — a glTF `componentType` integer is not one of
///   the supported glTF component types.
pub suberror GltfError {
  InvalidGlb(String)
  InvalidIndices(String)
  UnsupportedAccessorType(String)
  UnsupportedComponentType(Int32)
}

///|
/// The human-readable message for this error.
pub fn GltfError::message(self : GltfError) -> String {
  match self {
    InvalidGlb(message) | InvalidIndices(message) => message
    UnsupportedAccessorType(type_name) =>
      "unsupported accessor type: \{type_name}"
    UnsupportedComponentType(component_type) =>
      "unsupported component type: \{component_type}"
  }
}
