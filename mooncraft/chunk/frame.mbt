///|
/// A mesh section addressed relative to its owning level chunk.
#derive(Debug, ToJson)
pub struct ChunkSection {
  chunk_key : String
  x : Int32
  y : Int32
  z : Int32
}

///|
pub extend ChunkSection with Debug::{to_repr}

///|
pub extend ChunkSection with ToJson::{to_json}

///|
/// One MoonBit-prepared mesh upload for a level section.
pub struct ChunkMeshCommand {
  chunk_key : String
  x : Int32
  y : Int32
  z : Int32
  center_x : Double
  center_y : Double
  center_z : Double
  mesh : @mesh.MeshSplit
}

///|
/// One MoonBit-prepared color-buffer update for a rendered section.
pub struct ChunkRecolorCommand {
  chunk_key : String
  x : Int32
  y : Int32
  z : Int32
  colors : @mesh.MeshColorsSplit
}

///|
/// Work emitted by one world-runtime tick. The browser executes these commands
/// only by creating, replacing, recoloring, or disposing WebGPU resources.
pub struct ChunkRenderFrame {
  generated : FixedArray[String]
  evicted : FixedArray[String]
  mesh_updates : FixedArray[ChunkMeshCommand]
  recolors : FixedArray[ChunkRecolorCommand]
}
