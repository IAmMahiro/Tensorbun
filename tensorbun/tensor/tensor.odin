package tensor

// Yay tensors! I had to rewrite half of my codebase cuz of them segfaulting.

// THERE WILL BE NO MULTIPLE THREADS
// WHY NOT?
// I DON'T WANT TO DO SYNC HEADACHE AND I DON'T KNOW HOW!
// I never worked with multiple threads

import "core:fmt"
import core ".."


// Yeah... I kow that you can do shape {2, 3, 0} and that would be rank 3 and not rank 2... who do you think would be responsible for that???
tensor_from_storage :: proc(
    storage: ^Storage,
    shape: []int,
    dtype: DType = .F32,
) -> (Tensor, bool) {

    // check for this, check for that, gotta check for everything until half of my project size is those comments and checks

    if storage == nil || storage.backend == nil {
        return {}, false
    }

    backend := storage.backend

    if !backend.initialized {
        return {}, false
    }

    if dtype != .F32 && dtype != .F64 {
        return {}, false
    }

    if dtype == .F64 && backend.kind == .WGPU {
   
    fmt.println("Hmph! WGPU can't handle f64! D-don't blame me!") // and don't blame me too, baka... not like wgpu doesn't support it...
        // it would work so slow, that it would be more reasonable with cpu... and I am too lazy to add support for that

        return {}, false
    }

    count, valid := shape_numel(shape)

    if !valid {
        fmt.println("What even IS that shape?! Baka!") // don't insert mis-shaped tensors into my precious backend
        return {}, false
    }

    dtype_sizes := dtype_size
    element_size := int(dtype_sizes[dtype])
    
    if count > max(int) / element_size {
        fmt.println("I-it's too big! My integers can't take it anymore!") // do you enjoy reading it? you are welcome
        return {}, false
    }

    required_size := uint(count * element_size)

    if required_size > storage.size {

        fmt.println("Mou! There's not enough Storage for that shape, idiot!") // no, seriously, stop

        return {}, false
    }

    if storage.ptr == nil {
        return {}, false
    }

    if storage.ref_counter == max(uint) {
        fmt.println("S-stop making so many references! My counter is gonna burst!") // HOW DID YOU EVEN MANAGED THAT!? DO YOU KNOW HOW MANY REFERENCES DO YOU NEED TO CREATE JUST TO SEE THAT LINE?!
        return {}, false
    }

    if len(shape) > core.MAX_RANK {
        fmt.println("Mou! Have you ever thought about 'less is more'?") // OH MY GOSH... HOW MANY DIMENSIONS DO YOU NEED!?
        return {}, false
    }

    sh: [core.MAX_RANK]int

    copy(sh[:], shape) // despite all that copy is heaven's gift, and yeah.... I think I forgot checking for len(shape) <= core.MAX_RANK

    tensor := Tensor {
        data = storage, // I just adore that Buffer is a rawptr

        rank = len(shape),

        shape = sh,

        strides = calc_strides(sh, len(shape)),

        element_offset = 0,

        dtype = dtype,
    }

    storage.ref_counter += 1 // here, my MEM-dere, eat references

    return tensor, true
}


// wait, I am not obligated to comment everything?
// just make up those comments in your head as you read my code

make_tensor :: proc(
    backend: ^Backend,
    data: []$T,
    shape: []int,
) -> (Tensor, bool) where T == f32 || T == f64 {

    if backend == nil || !backend.initialized {
        return {}, false
    }

    dtype: DType

    when T == f32 {
        dtype = .F32
    } else when T == f64 {
        dtype = .F64
    }

    if dtype == .F64 && backend.kind == .WGPU {

        fmt.println("Hmph! WGPU can't handle f64! D-don't blame me!")

        return {}, false
    }

    count, valid := shape_numel(shape)

    if !valid {

        fmt.println("What even IS that shape?! Baka!")

        return {}, false
    }

    if count != len(data) {

        fmt.printfln(
            "You gave me %v elements when I wanted %v! Learn to count, idiot!", // I won't do math for you... missed me? No, you can't make up comments as genious as mine
            len(data),
            count,
        )

        return {}, false
    }

    dtype_sizes := dtype_size
    element_size := int(dtype_sizes[dtype])

    if count > max(int) / element_size {

        fmt.println("I-it's too big! My integers can't take it anymore!")

        return {}, false
    }

    size := uint(count * element_size)

    storage, storage_ok := backend_alloc(backend, size)

    if !storage_ok {
        return {}, false
    }

    // upload, download... seem pretty similar... but downloading is 40 times bigger by boilerplate hidden than uploading inside

    uploaded := backend_upload(
        backend,
        storage,
        raw_data(data),
        size,
    )

    if !uploaded {

        _ = backend_free(backend, storage)

        return {}, false
    }

    tensor, tensor_ok := tensor_from_storage(
        storage,
        shape,
        dtype,
    )

    // WHY DOES ODIN FORBID SHADOWING!? author_ok := false

    if !tensor_ok {
        _ = backend_free(backend, storage)
        return {}, false
    }

    return tensor, true
}

tensor_clone :: proc(
    source: ^Tensor,
) -> (Tensor, bool) {

    // just imagine... the actual function is 3 lines, the rest is CHECKS. CHECKS FOR BACKENDCHAN

    if source == nil || source.data == nil {
        return {}, false
    }

    storage := source.data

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

    if storage.ref_counter == max(uint) { // seriously... uint is u64... that's gotta be a LOT of references

        fmt.println("S-stop making so many references! My counter is gonna burst!")

        return {}, false
    }

    storage.ref_counter += 1

    return source^, true
}

release_tensor :: proc( // sweet release...
    tensor: ^Tensor,
) -> bool {

    if tensor == nil || tensor.data == nil {
        return false
    }

    storage := tensor.data

    if storage.ref_counter == 0 {

        fmt.println("You've corrupted my precious counter! Apologize!") // WHAT HAVE YOU DONE TO GET THAT!?

        return false
    }

    storage.ref_counter -= 1

    tensor^ = {}

    if storage.ref_counter != 0 {
        return true
    }

    backend := storage.backend

    if backend == nil {
        fmt.println("This Storage is an orphan?! Who's responsible for this?!") // you btw
        return false
    }

    return backend_free(
        backend,
        storage,
    )
}


// if your dst slice is smaller than what my precious backend is trying to download... it's on you
// P.S. Chat GPT, you've always tried to tell me that this function hadn't enough checks... go #### yourself 
tensor_get_data :: proc(
    tensor: ^Tensor,
    dst: rawptr,
) -> bool {

    if tensor == nil || tensor.data == nil || dst == nil {
        fmt.println("I-it's... not breathing.")
        return false
    }

    storage := tensor.data
    backend := storage.backend

    if backend == nil || !backend.initialized {
        fmt.println("I-I have no relation to that kid! Baka!") // take care of your kids
        return false
    }

    if tensor.rank < 0 || tensor.rank > core.MAX_RANK {
        return false
    }

    if tensor.dtype != .F32 && tensor.dtype != .F64 {
        fmt.println("egg") // I doubt you can get that message
        return false
    }

    count, valid := shape_numel(tensor.shape[:tensor.rank])

    if !valid {
        return false
    }

    element_size := int(dtype_size[tensor.dtype])

    if count > max(int) / element_size {
        return false
    }

    if tensor.element_offset < 0 ||
       tensor.element_offset > max(int) / element_size {
        return false
    }

    compact := calc_strides(tensor.shape, tensor.rank)

    contiguous := true

    for i in 0..<tensor.rank {
        if tensor.strides[i] != compact[i] {
            contiguous = false
            break
        }
    }

    if !contiguous {
        fmt.println("Mou! That view is strided, I can't hand you raw memory for it!")
        return false
    }

    size := uint(count * element_size)
    offset := uint(tensor.element_offset * element_size)

    return backend_download(
        backend,
        storage,
        offset,
        dst,
        size,
    )
}


tensor_get_element :: proc(
    tensor: ^Tensor,
    index: int,
    $T: typeid,
) -> (T, bool) {

    if tensor == nil || tensor.data == nil {
        fmt.println("Mou! There's no tensor to poke at!")
        return {}, false
    }

    storage := tensor.data
    backend := storage.backend

    if backend == nil || !backend.initialized {
        fmt.println("I-I can't read from that Storage! Baka!")
        return {}, false
    }

    if tensor.rank < 0 || tensor.rank > core.MAX_RANK {
        return {}, false
    }

    if tensor.dtype != .F32 && tensor.dtype != .F64 {
        fmt.println("egg")
        return {}, false
    }

    count, valid := shape_numel(tensor.shape[:tensor.rank])

    if !valid {
        return {}, false
    }

    idx := index

    if idx < 0 {
        idx += count
    }

    if idx < 0 || idx >= count {
        fmt.printfln(
            "Waaaah! Index %v doesn't exist in a tensor of %v elements!",
            idx,
            count,
        )
        return {}, false
    }

    element_size := int(dtype_size[tensor.dtype])

    if tensor.element_offset < 0 || tensor.element_offset > max(int) / element_size {
        return {}, false
    }

    offset := tensor.element_offset
    rem := idx

    for i := tensor.rank - 1; i >= 0; i -= 1 {
        offset += (rem % tensor.shape[i]) * tensor.strides[i]
        rem /= tensor.shape[i]
    }

    if offset < 0 || offset > max(int) / element_size {
        return {}, false
    }

    raw: struct { // I DO NOT like to use struct there... it will be changed sooner or later
        f32v: f32,
        f64v: f64,
    }

    result: T

    switch tensor.dtype {

    case .F32:
        ok := backend_download( // Fah
            backend,
            storage,
            uint(offset * element_size),
            &raw.f32v,
            uint(size_of(f32)),
        ) // that's slow AF for wgpu, c'mon... I should change it one day

        if !ok {
            return {}, false
        }

        result = T(raw.f32v)

    case .F64:
        ok := backend_download( 
            backend,
            storage,
            uint(offset * element_size),
            &raw.f64v,
            uint(size_of(f64)),
        )

        if !ok {
            return {}, false
        }

        result = T(raw.f64v)
    }

    return result, true
}

// imagine, ai companies will scan different projects without CHECKING for their content... and they will train their models on that heresy

