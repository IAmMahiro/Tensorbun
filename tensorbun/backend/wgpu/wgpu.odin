package backend_wgpu

import "core:mem"
import wgpu "../../wgpu_bindings"

// context

GPU_Context :: struct {
    instance: wgpu.Instance,
    adapter:  wgpu.Adapter,
    device:   wgpu.Device,
    queue:    wgpu.Queue,
}

adapter: wgpu.Adapter
device:  wgpu.Device

adapter_done: bool
device_done:  bool
map_done:     bool
map_ok:       bool

// callbacks

on_adapter :: proc "c" (
    status: wgpu.RequestAdapterStatus,
    result: wgpu.Adapter,
    message: string,
    u1, u2: rawptr,
) {
    if status == .Success {
        adapter = result
    }

    adapter_done = true
}

on_device :: proc "c" (
    status: wgpu.RequestDeviceStatus,
    result: wgpu.Device,
    message: string,
    u1, u2: rawptr,
) {
    if status == .Success {
        device = result
    }

    device_done = true
}

on_map :: proc "c" (
    status: wgpu.MapAsyncStatus,
    message: string,
    u1, u2: rawptr,
) {
    map_ok = status == .Success
    map_done = true
}

// high level magic I COPIED FROM WEB. seriously it's not mine

init_gpu :: proc() -> (GPU_Context, bool) {
    gpu: GPU_Context

    adapter = nil
    device = nil
    adapter_done = false
    device_done = false

    gpu.instance = wgpu.CreateInstance()

    if gpu.instance == nil {
        return {}, false
    }

    // Request adapter.
    wgpu.InstanceRequestAdapter(gpu.instance, nil, {
        mode = .AllowProcessEvents,
        callback = on_adapter,
    })

    for !adapter_done {
        wgpu.InstanceProcessEvents(gpu.instance)
    }

    if adapter == nil {
        wgpu.InstanceRelease(gpu.instance)
        return {}, false
    }

    gpu.adapter = adapter

    // Request device.
    wgpu.AdapterRequestDevice(gpu.adapter, nil, {
        mode = .AllowProcessEvents,
        callback = on_device,
    })

    for !device_done {
        wgpu.InstanceProcessEvents(gpu.instance)
    }

    if device == nil {
        wgpu.AdapterRelease(gpu.adapter)
        wgpu.InstanceRelease(gpu.instance)
        return {}, false
    }

    gpu.device = device
    gpu.queue = wgpu.DeviceGetQueue(gpu.device)

    return gpu, true
}

release_gpu :: proc(gpu: GPU_Context) {
    wgpu.QueueRelease(gpu.queue)
    wgpu.DeviceRelease(gpu.device)
    wgpu.AdapterRelease(gpu.adapter)
    wgpu.InstanceRelease(gpu.instance)
}

// gpu kernel 

GPU_Kernel :: struct {
    shader:   wgpu.ShaderModule,
    pipeline: wgpu.ComputePipeline,
    layout:   wgpu.BindGroupLayout,
}

make_kernel :: proc(
    gpu: GPU_Context,
    code: wgpu.StringView,
    entry_point: wgpu.StringView = "main",
) -> GPU_Kernel {
    kernel: GPU_Kernel

    source := wgpu.ShaderSourceWGSL {
        chain = {sType = .ShaderSourceWGSL},
        code = code,
    }

    kernel.shader = wgpu.DeviceCreateShaderModule(
        gpu.device, &{
            nextInChain = &source.chain,
        },
    )

    kernel.pipeline = wgpu.DeviceCreateComputePipeline(
        gpu.device, &{
            compute = {
                module = kernel.shader,
                entryPoint = entry_point,
            },
        },
    )

    kernel.layout = wgpu.ComputePipelineGetBindGroupLayout(
        kernel.pipeline, 0,
    )

    return kernel
}

release_kernel :: proc(kernel: GPU_Kernel) {
    wgpu.BindGroupLayoutRelease(kernel.layout)
    wgpu.ComputePipelineRelease(kernel.pipeline)
    wgpu.ShaderModuleRelease(kernel.shader)
}

// buffers btw

make_buffer :: proc(
    gpu: GPU_Context,
    size: u64,
    usage: bit_set[wgpu.BufferUsage; wgpu.Flags],
) -> wgpu.Buffer {
    return wgpu.DeviceCreateBuffer(gpu.device, &{
        size = size,
        usage = usage,
    })
}

release_buffer :: wgpu.BufferRelease

write_buffer :: proc(
    gpu: GPU_Context,
    buffer: wgpu.Buffer,
    offset: u64,
    data: rawptr,
    size: uint,
) {
    wgpu.QueueWriteBuffer(
        gpu.queue,
        buffer,
        offset,
        data,
        size,
    )
}

// high level magic for dispatch

dispatch :: proc(
    gpu: GPU_Context,
    kernel: GPU_Kernel,
    entries: []wgpu.BindGroupEntry,
    x: u32 = 1,
    y: u32 = 1,
    z: u32 = 1,
) {
    group := wgpu.DeviceCreateBindGroup(gpu.device, &{
        layout = kernel.layout,
        entryCount = uint(len(entries)),
        entries = raw_data(entries),
    })
    defer wgpu.BindGroupRelease(group)

    encoder := wgpu.DeviceCreateCommandEncoder(gpu.device)
    defer wgpu.CommandEncoderRelease(encoder)

    pass := wgpu.CommandEncoderBeginComputePass(encoder)

    wgpu.ComputePassEncoderSetPipeline(
        pass, kernel.pipeline,
    )

    wgpu.ComputePassEncoderSetBindGroup(
        pass, 0, group,
    )

    wgpu.ComputePassEncoderDispatchWorkgroups(
        pass, x, y, z,
    )

    wgpu.ComputePassEncoderEnd(pass)
    wgpu.ComputePassEncoderRelease(pass)

    commands := wgpu.CommandEncoderFinish(encoder, nil)
    defer wgpu.CommandBufferRelease(commands)

    wgpu.QueueSubmit(gpu.queue, {commands})
}

// high level magic reading

read_buffer :: proc(
    gpu: GPU_Context,
    buffer: wgpu.Buffer,
    size: uint,
) -> bool {
    map_done = false
    map_ok = false

    wgpu.BufferMapAsync(buffer, {.Read}, 0, size, {
        mode = .AllowProcessEvents,
        callback = on_map,
    })

    for !map_done {
        wgpu.DevicePoll(gpu.device, true)
        wgpu.InstanceProcessEvents(gpu.instance)
    }

    return map_ok
}

download :: proc(
    gpu: GPU_Context,
    source: wgpu.Buffer,
    offset: uint,
    size: uint,
    destination: rawptr,
) -> bool {
    readback := make_buffer(
        gpu,
        u64(size),
        {.MapRead, .CopyDst},
    )
    defer release_buffer(readback)

    encoder := wgpu.DeviceCreateCommandEncoder(gpu.device)
    defer wgpu.CommandEncoderRelease(encoder)

    wgpu.CommandEncoderCopyBufferToBuffer(
        encoder,
        source, u64(offset),
        readback, 0,
        u64(size),
    )

    commands := wgpu.CommandEncoderFinish(encoder, nil)
    defer wgpu.CommandBufferRelease(commands)

    wgpu.QueueSubmit(gpu.queue, {commands})

    if !read_buffer(gpu, readback, size) {
        return false
    }

    defer wgpu.BufferUnmap(readback)

    mapped := wgpu.BufferGetConstMappedRange(
        readback, 0, size,
    )

    if mapped == nil {
        return false
    }

    mem.copy_non_overlapping(
        destination,
        raw_data(mapped),
        int(size),
    )

    return true
}
