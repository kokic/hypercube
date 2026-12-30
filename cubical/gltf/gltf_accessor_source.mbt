///|
/// Resolved buffer layout shared by attribute and index decoding.
priv struct GltfAccessorSource {
  buffer : @ffi.ArrayBuffer
  component_type : Int32
  type_name : String
  count : Int32
  offset : Int32
  stride : Int32
}

///|
fn resolve_accessor_source(
  root : Json,
  buffers : Array[@ffi.ArrayBuffer?],
  accessor_index : Int32,
) -> GltfAccessorSource? {
  let fields = json_object(root)
  let accessors = json_array(json_field(fields, "accessors"))
  guard accessors.get(accessor_index) is Some(accessor_json) else { None }
  let accessor = json_object(accessor_json)
  let views = json_array(json_field(fields, "bufferViews"))
  let view_index = json_int(json_field(accessor, "bufferView"), fallback=-1)
  guard views.get(view_index) is Some(view_json) else { None }
  let view = json_object(view_json)
  let buffer_index = json_int(json_field(view, "buffer"), fallback=-1)
  guard buffers.get(buffer_index) is Some(Some(buffer)) else { None }
  let component_type : Int32 = @json.from_json(
    json_field(accessor, "componentType"),
  ) catch {
    _ => return None
  }
  Some({
    buffer,
    component_type,
    type_name: json_string(json_field(accessor, "type")),
    count: json_int(json_field(accessor, "count")),
    offset: json_int(json_field(view, "byteOffset")) +
    json_int(json_field(accessor, "byteOffset")),
    stride: json_int(json_field(view, "byteStride")),
  })
}

///|
fn read_accessor_from(
  root : Json,
  buffers : Array[@ffi.ArrayBuffer?],
  accessor_index : Int32,
) -> @ffi.Float32Array? {
  guard resolve_accessor_source(root, buffers, accessor_index) is Some(source) else {
    None
  }
  Some(
    read_accessor_values(
      source.buffer,
      source.component_type,
      source.type_name,
      source.count,
      source.offset,
      source.stride,
    ) catch {
      error => {
        log_gltf_error(
          "skipping accessor \{accessor_index}: \{error.message()}",
        )
        return None
      }
    },
  )
}

///|
/// Only a missing `indices` field denotes a non-indexed primitive.
fn read_primitive_indices(
  root : Json,
  buffers : Array[@ffi.ArrayBuffer?],
  primitive : Map[String, Json],
) -> FixedArray[UInt32]? raise {
  guard primitive.get("indices") is Some(index) else { return None }
  let accessor_index : Int32 = @json.from_json(index)
  guard resolve_accessor_source(root, buffers, accessor_index) is Some(source) else {
    fail("invalid index accessor \{accessor_index}")
  }
  guard source.type_name == "SCALAR" && source.count > 0 else {
    fail("expected non-empty SCALAR index accessor \{accessor_index}")
  }
  Some(
    read_indices(
      source.buffer,
      source.component_type,
      source.count,
      source.offset,
      source.stride,
    ) catch {
      error => fail("indices \{accessor_index}: \{error.message()}")
    },
  )
}
