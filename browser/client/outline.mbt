///|
fn outline_lines(boxes : Array[@shape.Box]) -> Array[Float] {
  let planes = Array::makei(3, axis => {
    let cuts : Array[Float] = []
    for box in boxes {
      cuts.push(box.min[axis])
      cuts.push(box.max[axis])
    }
    if boxes.length() > 1 {
      cuts.sort()
      cuts.dedup()
    }
    cuts
  })
  let lines : Array[Float] = []
  for axis in 0..<3 {
    let u = (axis + 1) % 3
    let v = (axis + 2) % 3
    let cuts = planes[axis]
    fn segment(start : Float, end : Float, a : Float, b : Float) -> Unit {
      match axis {
        0 => lines.append([start, a, b, end, a, b])
        1 => lines.append([b, start, a, b, end, a])
        _ => lines.append([a, b, start, a, b, end])
      }
    }

    // Between successive box planes the cross section cannot change. Each
    // bit is one quadrant at (a, b); a full row or column is a flat face.
    fn is_edge(t : Float, a : Float, b : Float) -> Bool {
      let mut mask = 0
      for { min, max } in boxes {
        guard min[axis] <= t && t < max[axis] &&
          min[u] <= a && a <= max[u] && min[v] <= b && b <= max[v] else {
          continue
        }
        let row = if a == min[u] {
          0b10
        } else if a == max[u] {
          0b01
        } else {
          0b11
        }
        if b > min[v] {
          mask = mask | row
        }
        if b < max[v] {
          mask = mask | (row << 2)
        }
      }
      match mask {
        0b0000 | 0b1111 | 0b0011 | 0b1100 | 0b0101 | 0b1010 => false
        _ => true
      }
    }

    for a in planes[u] {
      for b in planes[v] {
        if boxes.length() == 1 {
          segment(cuts[0], cuts[1], a, b)
          continue
        }
        for i, t in cuts; start = None {
          if i + 1 < cuts.length() && is_edge(t, a, b) {
            continue Some(start.unwrap_or(t))
          }
          if start is Some(from) {
            segment(from, t, a, b)
          }
          continue None
        }
      }
    }
  }
  lines
}
