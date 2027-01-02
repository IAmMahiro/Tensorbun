package ops

import "core:fmt"
import t ".."
import core "../.."

Axis_Slice :: struct {
    start: Maybe(int),
    end: Maybe(int),
    step: int // 0 is 1 btw
}

slice_full   :: proc(step := 1) -> Axis_Slice { return {nil, nil, step} }
slice_from   :: proc(start: int, step := 1) -> Axis_Slice { return {start, nil, step} }
slice_to     :: proc(end: int, step := 1) -> Axis_Slice { return {nil, end, step} }
slice_range  :: proc(start, end: int, step := 1) -> Axis_Slice { return {start, end, step} }
slice_index  :: proc(i: int) -> Axis_Slice { return {i, i + 1, 1} }


resolve_axis :: proc(dim, stride: int, s: Axis_Slice) -> (offset_delta, new_len, new_stride: int, ok: bool) // waaaaaaah... so much code for that!?
{
    step := s.step
    if step == 0 { step = 1 }

    start, has_start := s.start.? // HOW IS THAT VALID CODE!?
    end, has_end := s.end.? // honestly that's dark magic i will never use again probably.

    // negative indices count from the end, python does the same, i did not invent this
    if has_start && start < 0 { start += dim }
    if has_end && end < 0 { end += dim }

    if !has_start { start = step > 0 ? 0 : dim - 1 }
    if !has_end { end = step > 0 ? dim : -1 }

    // that next thing was a very complex math thing to copy from llm
    // P.S. the llm was WRONG, the +1 made every length off by one, and then some.

    if step > 0 {
        if start < 0 { start = 0 }
        if start > dim { start = dim }
        if end < start { end = start }
        if end > dim {end = dim}
        // ceil division
        new_len = (end - start + step - 1) / step
    } else {
        if start >= dim { start = dim - 1 }
        if start < 0    { start = -1 }
        if end < -1     { end = -1 }
        if end > start  { end = start + 1 }
        new_len = (start - end + (-step) - 1) / (-step)
    }

    // welp, no more ai in that file after that line

    if new_len < 0 { new_len = 0 }

    off_start := start
    if off_start < 0 { off_start = 0 }

    offset_delta = off_start * stride
    new_stride   = stride * step
    ok = true
    return
}

tensor_slice :: proc(tensor: ^t.Tensor, spec: []Axis_Slice) -> (out: t.Tensor, ok: bool) {
    if tensor == nil || tensor.data == nil || tensor.data.backend == nil { fmt.println("Idiot! Your tensor is bad!"); return {}, false } // Let's not forget that user can put here garbage
    if len(spec) > tensor.rank {
        fmt.println("Where do you think all those axis slices should go!? Bad rank, baka!"); return {}, false
    }

    new_shape   : [core.MAX_RANK]int
    new_strides : [core.MAX_RANK]int
    offset := tensor.element_offset

    for i in 0..<tensor.rank {
        dim := tensor.shape[i]
        stride := tensor.strides[i]

        s := i < len(spec) ? spec[i] : slice_full() // ternary? trenary? I forgor how is that called.... nyah trentrarary

        delta, nlen, nstride, ok2 := resolve_axis(dim, stride, s)
        if !ok2 { return {}, false }

        offset        += delta
        new_shape[i]   = nlen
        new_strides[i] = nstride
    }

    storage := tensor.data

    if storage.backend == nil {
        fmt.println("I-I have no relation to that!")
        return {}, false
    }

    if !storage.backend.initialized {
        return {}, false
    }

    if storage.ref_counter == 0 {
        fmt.println("That Storage is already gone... n-not that I miss it!")
        return {}, false
    }

    if storage.ref_counter == max(uint) {

        fmt.println("S-stop making so many references! My counter is gonna burst!")

        return {}, false
    }

    out = t.Tensor{}
    out.data = storage
    tensor.data.ref_counter += 1
    out.element_offset = offset
    out.shape          = new_shape
    out.strides        = new_strides
    out.rank           = tensor.rank
    out.dtype          = tensor.dtype

    return out, true
}