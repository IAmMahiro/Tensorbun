package example

import "tensorbun/tensor"
import "tensorbun/tensor/ops"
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

    // sh, r, ok := ops.broadcast_shape(
    //     {2, 2}, 
    //     {1, 1, 2}
    // )

    // fmt.println(sh)

    // fmt.println(ops.broadcast_strides({2, 2}, {2, 1}, sh[:r]))

    t2, t2ok := ops.tensor_slice(&t, {ops.slice_index(1)})
    defer tensor.release_tensor(&t2)
    fmt.println(t2)
}