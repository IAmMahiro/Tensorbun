package ops

import "core:math"
import "core:fmt"
import core "../.."

// thanks to chatgpt for math

broadcast_shape :: proc(a, b: []int, allocator := context.allocator) -> ([core.MAX_RANK]int, int, bool) {
    res : [core.MAX_RANK]int

    l_a, l_b := len(a), len(b)

    n := max(l_a, l_b) // imagine... somehow that operation CAN NOT FAIL

    new_a, err_a := make_dynamic_array_len([dynamic]int, (n - l_a), allocator=allocator); for &i in new_a { i = 1 } // why aren't there any tuples!? I JUST WANT TO (1,) * (n-l_a)
    if err_a != .None {
        fmt.println("Waaaah! Allocator chan is bulling me!") // bad allocator chan
        return res, -1, false
    }
    
    new_b, err_b := make_dynamic_array_len([dynamic]int, (n - l_b), allocator=allocator); for &i in new_b { i = 1 }
    if err_b != .None {
        fmt.println("Waaaah! Allocator chan is bulling me!")
        return res, -1, false
    }

    defer delete(new_a) // huh... I mean... delete CAN fail... it returns an optional error... I don't want to CHECK that one

    defer delete(new_b) // i doubt it will happen right?

    for i in a {
        append(&new_a, i) // yeah... that one can
    }

    for i in b {
        append(&new_b, i)
    }

    result, err_r := make_dynamic_array([dynamic]int, allocator=allocator)

    defer delete(result)

    for i in 0..<n {
        x := new_a[i]
        y := new_b[i]

        if x == y {
            append(&result, x)
        } else if x == 1 {
            append(&result, y)
        } else if y == 1 {
            append(&result, x)
        } else {
            fmt.println("Idiot! Those shapes aren't broadcastable, baka!")
            return res, -1, false
        }
    }

    rank := len(result)

    if rank > core.MAX_RANK {
        fmt.println("Mou! Not like I can't give you an answer, I can! but it's longer than it should be!")
        return res, rank, false
    }

    copy(res[:], result[:])

    return res, rank, true
}

broadcast_strides :: proc(shape: []int, strides: []int, target: []int, allocator := context.allocator) -> ([core.MAX_RANK]int, bool) {
    l_t := len(target)
    l_s := len(shape)

    diff := l_t - l_s

    res : [8]int

    if diff < 0 {
        fmt.println("How dare you!? Did you gave me a wrong target!?")
        return res, false
    }

    new_shape, err_sh := make_dynamic_array_len([dynamic]int, diff, allocator=allocator); for &i in new_shape { i = 1 }
    if err_sh != .None {
        fmt.println("Waaaah! Allocator chan is bulling me!")
        return res, false
    }

    new_strides, err_st := make_dynamic_array_len([dynamic]int, diff, allocator=allocator); for &i in new_strides { i = 0 }
    if err_st != .None {
        fmt.println("Waaaah! Allocator chan is bulling me!")
        return res, false
    }

    for i in shape {
        append(&new_shape, i)
    }

    for i in strides {
        append(&new_strides, i)
    }

    defer delete(new_shape) // allocator don't bully me and delete it as a good boy
    defer delete(new_strides) // I don't want memory chan leaking

    result, err_r := make_dynamic_array([dynamic]int, allocator=allocator)
    defer delete(result)

    for i in 0..<l_t {
        dim := new_shape[i]
        stride := new_strides[i]
        out := target[i]

        if dim == out {
            append(&result, stride)
        } else if dim == 1 {
            append(&result, 0)
        } else {
            fmt.println("Mou, you broke something so I can't broadcast it! Not like I wanted anyway.")
            return res, false
        }
    }

    rank := len(result)

    if rank > core.MAX_RANK {
        fmt.println("Mou! Not like I can't give you an answer, I can! but it's longer than it should be!")
        return res, false
    }

    copy(res[:], result[:])

    return res, true
}