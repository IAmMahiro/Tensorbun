package example

import "tensorbun/tensor"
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
    if !tensor_ok { return }

    defer tensor.release_tensor(&t)

    fmt.println(t)
}