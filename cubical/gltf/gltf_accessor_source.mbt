///|
/// Resolved buffer layout shared by attribute and index decoding.
priv struct GltfAccessorSource {
  buffer : @ffi.ArrayBuffer
  component_type : Int32
  type_name : String
  count : Int32
  offset : Int32
  available_bytes : Int32
  stride : Int32?
}

///|
fn resolve_accessor_source(
  root : Json,
  buffers : Array[@ffi.ArrayBuffer?],
  accessor_index : Int32,
) -> GltfAccessorSource raise {
  let fields = json_object(root)
  let accessors = json_array(json_field(fields, "accessors"))
  guard accessors.get(accessor_index) is Some(accessor_json) else {
    fail("missing accessor \{accessor_index}")
  }
  let accessor = json_object(accessor_json)
  let views = json_array(json_field(fields, "bufferViews"))
  let view_index : Int32 = @json.from_json(json_field(accessor, "bufferView"))
  guard views.get(view_index) is Some(view_json) else {
    fail("missing bufferView \{view_index}")
  }
  let view = json_object(view_json)
  let buffer_index : Int32 = @json.from_json(json_field(view, "buffer"))
  guard buffers.get(buffer_index) is Some(Some(buffer)) else {
    fail("missing buffer \{buffer_index}")
  }
  fn byte_offset(fields : Map[String, Json]) -> Int32 raise {
    match fields.get("byteOffset") {
      None => 0
      Some(value) => @json.from_json(value)
    }
  }
  let start = byte_offset(view)
  let length : Int32 = @json.from_json(json_field(view, "byteLength"))
  let relative = byte_offset(accessor)
  guard start >= 0 &&
    length > 0 &&
    start <= @int.MAX_VALUE - length &&
    start + length <= buffer.byte_length() else {
    fail("bufferView \{view_index} exceeds addressable range of buffer \{buffer_index}")
  }
  guard relative >= 0 && relative < length else {
    fail("accessor \{accessor_index} outside bufferView \{view_index}")
  }
  {
    buffer,
    component_type: @json.from_json(json_field(accessor, "componentType")),
    type_name: @json.from_json(json_field(accessor, "type")),
    count: @json.from_json(json_field(accessor, "count")),
    offset: start + relative,
    available_bytes: length - relative,
    stride: view.get("byteStride").map(value => @json.from_json(value)),
  }
}

///|
fn read_accessor_from(
  root : Json,
  buffers : Array[@ffi.ArrayBuffer?],
  accessor_index : Int32,
) -> @ffi.Float32Array? {
  guard accessor_index >= 0 else { None }
  let source = resolve_accessor_source(root, buffers, accessor_index) catch {
    _ => return None
  }
  Some(
    read_accessor_values(
      source.buffer,
      source.component_type,
      source.type_name,
      source.count,
      source.offset,
      source.stride.unwrap_or(0),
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
  vertex_count~ : Int32,
) -> FixedArray[UInt32]? raise {
  guard primitive.get("indices") is Some(index) else { return None }
  let accessor_index : Int32 = @json.from_json(index)
  let source = resolve_accessor_source(root, buffers, accessor_index)
  Some(
    source.read_indices(vertex_count.reinterpret_as_uint()) catch {
      error => fail("indices \{accessor_index}: \{error.message()}")
    },
  )
}
