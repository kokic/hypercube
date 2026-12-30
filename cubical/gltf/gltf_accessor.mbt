///|
fn component_count(type_name : String) -> Int32 raise GltfError {
  match type_name {
    "SCALAR" => 1
    "VEC2" => 2
    "VEC3" => 3
    "VEC4" => 4
    _ => raise GltfError::UnsupportedAccessorType(type_name)
  }
}

///|
fn component_byte_size(component_type : Int32) -> Int32 raise GltfError {
  if component_type == 5120 || component_type == 5121 {
    1
  } else if component_type == 5122 || component_type == 5123 {
    2
  } else if component_type == 5125 || component_type == 5126 {
    4
  } else {
    raise GltfError::UnsupportedComponentType(component_type)
  }
}

///|
fn read_component(
  view : @ffi.DataView,
  offset : Int32,
  component_type : Int32,
) -> Float {
  if component_type == 5120 {
    Float::from_int(view.get_int8(offset))
  } else if component_type == 5121 {
    Float::from_int(view.get_uint8(offset))
  } else if component_type == 5122 {
    Float::from_int(view.get_int16_le(offset))
  } else if component_type == 5123 {
    Float::from_int(view.get_uint16_le(offset))
  } else if component_type == 5125 {
    Float::from_int(view.get_uint32_le(offset))
  } else {
    Float::from_double(view.get_float32_le(offset))
  }
}

///|
/// Read a typed glTF accessor into a flat Float32Array.
///
/// Raises `GltfError` when the accessor type or component type is unsupported.
pub fn read_accessor_values(
  buffer : @ffi.ArrayBuffer,
  component_type : Int32,
  type_name : String,
  count : Int32,
  byte_offset : Int32,
  byte_stride : Int32,
) -> @ffi.Float32Array raise GltfError {
  let comps = component_count(type_name)
  let comp_bytes = component_byte_size(component_type)
  let stride = if byte_stride > 0 { byte_stride } else { comp_bytes * comps }
  let view = @ffi.DataView::new(buffer)
  let out = @ffi.Float32Array::new(count * comps)
  let out_vals = out.values()
  for i in 0..<count {
    let base = byte_offset + i * stride
    for c in 0..<comps {
      let off = base + c * comp_bytes
      out_vals[i * comps + c] = read_component(view, off, component_type).to_double()
    }
  }
  out
}

///|
priv struct GltfIndexComponent {
  width : Int32
  read : (@ffi.DataView, Int32) -> Int32
}

///|
/// Keep indices integral: Float32 cannot represent every unsigned 32-bit index.
fn GltfAccessorSource::read_indices(
  self : GltfAccessorSource,
  vertex_count : UInt32,
) -> FixedArray[UInt32] raise GltfError {
  guard self.type_name == "SCALAR" && self.count > 0 else {
    raise GltfError::InvalidIndices("expected non-empty SCALAR accessor")
  }
  let component : GltfIndexComponent = match self.component_type {
    5121 => { width: 1, read: @ffi.DataView::get_uint8 }
    5123 => { width: 2, read: @ffi.DataView::get_uint16_le }
    5125 => { width: 4, read: @ffi.DataView::get_uint32_le }
    _ => raise GltfError::UnsupportedComponentType(self.component_type)
  }
  let stride = self.stride.unwrap_or(component.width)
  // Count strides after the first element without overflowing count * stride.
  guard stride >= component.width &&
    self.available_bytes >= component.width &&
    self.count - 1 <= (self.available_bytes - component.width) / stride else {
    raise GltfError::InvalidIndices("invalid stride or truncated index data")
  }
  let view = @ffi.DataView::new(self.buffer)
  FixedArray::makei(self.count, i => {
    let offset = self.offset + i * stride
    let index = (component.read)(view, offset).reinterpret_as_uint()
    guard index < vertex_count else {
      raise GltfError::InvalidIndices(
        "index \{index} outside \{vertex_count} vertices",
      )
    }
    index
  })
}
