package tensor

import "base:runtime"
import core ".."

import "../backend/wgpu"


Backend_Kind :: enum {
    CPU,
    WGPU,
}


DType :: enum {
    F32,
    F64,
}


Backend_Context :: union {
    wgpu.GPU_Context,
}


Backend :: struct {
    kind: Backend_Kind,

    allocator: runtime.Allocator,

    _context: Backend_Context,

    // Number of currently allocated Storage objects.
    live_storage_count: uint,

    initialized: bool,
}


Storage :: struct {
    // CPU pointer or WGPU Buffer handle.
    ptr: rawptr,

    // Allocation size in bytes.
    size: uint,

    // Number of Tensor handles referencing this Storage.
    ref_counter: uint,

    // Backend responsible for this allocation.
    backend: ^Backend,
}


Tensor :: struct {
    // Shared storage.
    data: ^Storage,

    rank: int,

    // These values use elements, not bytes.
    shape: [core.MAX_RANK]int,
    strides: [core.MAX_RANK]int,

    element_offset: int,

    dtype: DType,
}