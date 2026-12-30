package backend_blas

import "core:c"

foreign import openblas "system:blas"

foreign openblas {
    // C = aAB + bC, a = 1, b = 0, A[MxK] B[KxN] C[MxN]
    cblas_sgemm :: proc "c" (
        order: c.int,
        trans_a: c.int,
        trans_b: c.int,

        m, n, k: c.int,

        alpha: f32,

        a: ^f32,
        lda: c.int,

        b: ^f32,
        ldb: c.int,

        beta: f32,

        out: ^f32,
        ldc: c.int,
    ) ---

    // C = aAB + bC, a = 1, b = 0, A[MxK] B[KxN] C[MxN]
    cblas_dgemm :: proc "c" (
        order: c.int,
        trans_a: c.int,
        trans_b: c.int,

        m, n, k: c.int,

        alpha: f64,

        a: ^f64,
        lda: c.int,

        b: ^f64,
        ldb: c.int,

        beta: f64,

        out: ^f64,
        ldc: c.int,
    ) ---
}

CBLAS_ROW_MAJOR :: c.int(101)
CBLAS_COL_MAJOR :: c.int(102)

CBLAS_NO_TRANS :: c.int(111)
CBLAS_TRANS    :: c.int(112)

// C = aAB + bC, a = 1, b = 0, A[MxK] B[KxN] C[MxN]
gemm :: proc(m, n, k : i32, a, b, c: ^$T, lda, ldb, ldc: i32, alpha : f64 = 1.0, beta : f64 = 0.0, trans_a : bool = false, trans_b : bool = false) 
where T == f32 || T == f64 {
    when T == f32 {
        cblas_sgemm(
            CBLAS_ROW_MAJOR,
            trans_a ? CBLAS_TRANS : CBLAS_NO_TRANS,
            trans_b ? CBLAS_TRANS : CBLAS_NO_TRANS,
            m, n, k,
            T(alpha),
            a,
            lda,
            b,
            ldb,
            T(beta),
            c,
            ldc        
        )
    } else when T == f64 {
        cblas_dgemm(
            CBLAS_ROW_MAJOR,
            trans_a ? CBLAS_TRANS : CBLAS_NO_TRANS,
            trans_b ? CBLAS_TRANS : CBLAS_NO_TRANS,
            m, n, k,
            T(alpha),
            a,
            lda,
            b,
            ldb,
            T(beta),
            c,
            ldc        
        )
    }
    
}
