package tensor

import "core:mem"
import "core:fmt"

import "../backend/wgpu"
import "../wgpu_bindings"

import core ".."


Buffer :: wgpu_bindings.Buffer

dtype_size := [DType]uint {
    .F32 = uint(size_of(f32)),
    .F64 = uint(size_of(f64)),
}

init_backend :: proc(
    kind: Backend_Kind,
    allocator := context.allocator,
) -> (Backend, bool) {

    ctx: Backend_Context
    ok := true

    switch kind {

    case .CPU:

    case .WGPU:
        ctx, ok = wgpu.init_gpu()

        if !ok {
            fmt.println("Hmph! The GPU failed to initialize. It's not my fault!")
            return {}, false
        }
    }

    backend := Backend {
        kind = kind,

        allocator = allocator,

        _context = ctx,

        live_storage_count = 0,

        initialized = true,
    }

    return backend, true
}

release_backend :: proc(backend: ^Backend) -> bool {

    if backend == nil {
        return false
    }

    if !backend.initialized {
        return false
    }

    if backend.live_storage_count != 0 {

        fmt.printfln(
            "I-idiot! There are still %v Storage objects alive! I can't release the backend yet!",
            backend.live_storage_count,
        )

        return false
    }

    switch backend.kind {

    case .CPU:

    case .WGPU:
        wgpu.release_gpu(
            backend._context.(wgpu.GPU_Context),
        )
    }

    backend._context = {}

    backend.initialized = false

    return true
}

backend_alloc :: proc(
    backend: ^Backend,
    size: uint,
) -> (^Storage, bool) {

    // Yay! even more checks for me to write
    // I like checks so much
    // I love them so much, that I am going to go insane checking everything
    // most of my code is CHECKS, cuz I LIKE CHECKS, cuz THERE ARE FOOLS WHO NEED THEM
    // me for example

    if backend == nil || !backend.initialized {
        return nil, false
    }

    if size == 0 || size > uint(max(int)) {
        return nil, false
    }

    storage, storage_err := mem.new(
        Storage,
        allocator = backend.allocator,
    )

    if storage_err != .None || storage == nil {
        fmt.println("B-baka! I couldn't allocate Storage metadata!")
        return nil, false
    }

    // interesting! did you know? gpu mem management is hard! especially when you gotta do one api for both computational devices

    switch backend.kind {

    case .CPU: {

        ptr, alloc_err := mem.alloc(
            int(size),
            allocator = backend.allocator,
        )

        if alloc_err != .None || ptr == nil {

            fmt.println("It's not like I wanted to allocate your CPU buffer anyway!")

            _ = mem.free(
                storage,
                allocator = backend.allocator,
            )

            return nil, false
        }

        storage^ = Storage {
            ptr = ptr,
            size = size,
            ref_counter = 0,
            backend = backend,
        }
    }

    case .WGPU: {

        // thanks god i stole those bindings from web by the way, so little boilerplate

        buf := wgpu.make_buffer(
            backend._context.(wgpu.GPU_Context),
            u64(size),
            {.Storage, .CopySrc, .CopyDst},
        )

        storage^ = Storage {
            ptr = buf,
            size = size,
            ref_counter = 0,
            backend = backend,
        }

        if storage.ptr == nil {

            fmt.println("Ugh! The GPU buffer refused to cooperate. Don't blame me!")

            _ = mem.free(
                storage,
                allocator = backend.allocator,
            )

            return nil, false
        }
    }

    }

    backend.live_storage_count += 1

    return storage, true
}

backend_free :: proc(
    backend: ^Backend,
    storage: ^Storage,
) -> bool {

    // MORE CHECKS MORE CHECKS MORE CHECKS MORE CHECKS MORE CHECKS MORE CHECKS MORE CHECKS MORE CHECKS

    if backend == nil || storage == nil {
        return false
    }

    if !backend.initialized {
        return false
    }

    if storage.backend != backend {

        fmt.println("H-huh?! That Storage belongs to another backend, idiot!")

        return false
    }

    if storage.ref_counter != 0 {

        fmt.printfln(
            "D-don't free it yet, baka! %v tensors are still using it!",
            storage.ref_counter,
        )

        return false
    }

    if backend.live_storage_count == 0 {

        fmt.println("Hmph! The storage counter is corrupted. What did you do?!")

        return false
    }

    switch backend.kind {

    case .CPU: {

        err := mem.free(
            storage.ptr,
            allocator = backend.allocator,
        )

        if err != .None {

            fmt.println("I-it's not like I couldn't free the CPU buffer... Okay, I couldn't!")

            return false
        }
    }

    case .WGPU: {

        wgpu.release_buffer(
            Buffer(storage.ptr),
        )
    }

    }

    // do i need to nil it? that's like making a variable... we don't nil those? I gotta nil, so people wo't use them

    storage.ptr = nil
    storage.size = 0
    storage.backend = nil

    backend.live_storage_count -= 1 // gotta do that for my tsundere backend

    err := mem.free(
        storage,
        allocator = backend.allocator,
    )

    if err != .None {

        fmt.println("Baka! The Storage metadata wouldn't free itself!")

        return false
    }

    return true
}

backend_upload :: proc(
    backend: ^Backend,
    storage: ^Storage,
    ptr_src: rawptr,
    size: uint,
) -> bool {

    // why do i even need so many checks... the wouldn't be that many people who would need that, right?

    if backend == nil || storage == nil {
        return false
    }

    if !backend.initialized {
        return false
    }

    if storage.backend != backend {
        return false
    }

    if size > storage.size {
        fmt.println("Ahhh~ Too big~ idiot! I can't handle it~ The upload exceeds the Storage size!") // get used to it
        return false
    }

    if size == 0 {
        return true
    }

    if ptr_src == nil || storage.ptr == nil {
        return false
    }

    switch backend.kind {

    case .CPU: {

        mem.copy(
            storage.ptr,
            ptr_src,
            int(size),
        )
    }

    case .WGPU: {

        // buffers work similar to slices, but you can't touch them directly, sounds lonely

        wgpu.write_buffer(
            backend._context.(wgpu.GPU_Context),
            Buffer(storage.ptr),
            0,
            ptr_src,
            size,
        )
    }

    }

    return true
}

backend_download :: proc(
    backend: ^Backend,
    storage: ^Storage,
    offset: uint,
    ptr_dst: rawptr,
    size: uint,
) -> bool {

    // WHY ARE THERE SO MANY CHECKS!?

    if backend == nil || storage == nil {
        return false
    }

    if !backend.initialized || storage.backend != backend {
        return false
    }

    if offset > storage.size || size > storage.size - offset {
        fmt.println("Oh gosh~ It won't fit~ M-mou! The download exceeds the Storage size!") // that wouldn't be my fault you know?
        return false
    }

    if size == 0 {
        return true
    }

    if ptr_dst == nil || storage.ptr == nil {
        return false
    }

    switch backend.kind {
        case .CPU: {
            src := cast([^]u8)storage.ptr

            mem.copy(
                ptr_dst,
                &src[offset],
                int(size),
            )

            return true
        }

        case .WGPU: {

            // downloading requires a lot of boilerplate, a lot of things is going on under .download... you'll hardly ever need it
            // you will never see what I went through writing ALL THOSE CHECKS
            return wgpu.download(
                backend._context.(wgpu.GPU_Context),
                Buffer(storage.ptr),
                offset,
                size,
                ptr_dst,
            )
        }

    }

    return false
}


shape_numel :: proc(
    shape: []int,
) -> (int, bool) {

    // CHECKS... EVEN THERE

    if len(shape) > core.MAX_RANK {
        return 0, false
    }

    n := 1

    for dim in shape {

        if dim <= 0 {
            return 0, false
        }

        if n > max(int) / dim {
            return 0, false
        }

        n *= dim
    }

    return n, true
}


numel :: proc(shape: []int) -> int {

    // finally no checks, wait... why do I need another numel???

    n, ok := shape_numel(shape)

    if !ok {
        return -1
    }

    return n
}

calc_strides :: proc(
    shape: [core.MAX_RANK]int,
    rank: int,
) -> [core.MAX_RANK]int {

    strides: [core.MAX_RANK]int

    if rank < 0 || rank > core.MAX_RANK { // fdhshfgjdhgeterhghdfeeeeee
        return strides
    }

    stride := 1

    for i := rank - 1; i >= 0; i -= 1 {
        strides[i] = stride
        stride *= shape[i]
    }

    return strides
}