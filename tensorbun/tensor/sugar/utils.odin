package sugar

import "core:fmt"
import "core:strings"

import ".."


Tensor_Format_Options :: struct {
    precision: int,
    scientific: bool,
}


print_tensor :: proc(
    t: ^tensor.Tensor,
    opts := Tensor_Format_Options{precision = 3},
) -> string {

    if t == nil || t.data == nil {
        return "Mou! There's no tensor to print!"
    }

    if t.rank < 0 || t.rank >= len(t.shape) {
        return "Baka! That rank is not something I can print!"
    }

    count := tensor.numel(t.shape[:t.rank])

    if count < 0 {
        return "What even IS that shape?!"
    }

    if t.rank == 0 {
        return format_number(t, 0, opts)
    }

    sb := strings.builder_make()

    format_dim(t, 0, 0, &sb, opts)

    return strings.to_string(sb)
}

format_dim :: proc(
    t: ^tensor.Tensor,
    dim: int,
    index: int,
    sb: ^strings.Builder,
    opts: Tensor_Format_Options,
) {
    strings.write_string(sb, "[")

    for i in 0..<t.shape[dim] {
        if i > 0 {
            strings.write_string(sb, ", ")
        }

        next := index + i * t.strides[dim]

        if dim == t.rank - 1 {
            strings.write_string(sb, format_number(t, next, opts))
        } else {
            format_dim(t, dim + 1, next, sb, opts)
        }
    }

    strings.write_string(sb, "]")
}

format_number :: proc(
    t: ^tensor.Tensor,
    index: int,
    opts: Tensor_Format_Options,
) -> string {
    precision := opts.precision

    if precision < 0 {
        precision = 0
    }

    format_spec := "%.*f"

    if opts.scientific {
        format_spec = "%.*e"
    }

    if t.dtype == .F32 {
        val, ok := tensor.tensor_get_element(t, index, f32)

        if !ok {
            return "???"
        }

        return fmt.aprintf(format_spec, precision, val)
    }

    val, ok := tensor.tensor_get_element(t, index, f64)

    if !ok {
        return "???"
    }

    return fmt.aprintf(format_spec, precision, val)
}