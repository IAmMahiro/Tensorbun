package example

import "tensorbun/tensor"
import "tensorbun/tensor/ops"
import "tensorbun/tensor/sugar"
import "core:fmt"


main :: proc() {
    backend, backend_ok := tensor.init_backend(.WGPU)

    if !backend_ok {
        return
    }

    defer assert(tensor.release_backend(&backend))

    t, tensor_ok := tensor.make_tensor(
        &backend,
        []f32{
            0.2,
            4.5,
            5.0,
            1.2
        },
        {2, 2},
    )
    defer tensor.release_tensor(&t)

    fmt.println(t)

    t2, t2ok := ops.tensor_slice(&t, {ops.slice_index(1)})
    defer tensor.release_tensor(&t2)
    fmt.println(t2)

    val, ok := tensor.tensor_get_element(&t, 3, f32)

    if ok {
        fmt.printfln("element 3 is %v", val)
    }

    neg_val, neg_ok := tensor.tensor_get_element(&t, -1, f32)

    if neg_ok {
        fmt.printfln("element -1 is %v", neg_val)
    }

    fmt.println(sugar.print_tensor(&t))
    fmt.println(sugar.print_tensor(&t2))
    fmt.println(sugar.print_tensor(&t, {precision = 1, scientific = true}))
}