# How many threads are fastest? Run it once per thread count, for example:
#     for t in 4 6 8 10 12; do julia -t $t thread_test.jl; done
# "compute" stays inside each core's own cache. "grid" updates a large 3D grid, as many simulations do.
using Base.Threads

function multiply_add!(a, b, c, rounds)
    for _ in 1:rounds
        @inbounds @simd for i in eachindex(a, b, c)
            x = a[i]; y = b[i]; z = c[i]
            x = muladd(x, y, z); x = muladd(x, y, z); x = muladd(x, y, z); x = muladd(x, y, z)
            x = muladd(x, y, z); x = muladd(x, y, z); x = muladd(x, y, z); x = muladd(x, y, z)
            a[i] = x
        end
    end
end

function compute(seconds)
    rounds = zeros(Int, 64nthreads())           # 64 apart, so that threads don't share a cache line
    stop = time() + seconds
    @threads :static for t in 1:nthreads()
        a = fill(0.5, 1024); b = fill(0.5, 1024); c = fill(0.25, 1024); n = 0
        while time() < stop
            multiply_add!(a, b, c, 2000); n += 2000
        end
        rounds[64(t - 1) + 1] = n
    end
    sum(rounds) * 1024 * 16 / seconds / 1e9
end

function laplacian!(v, u, n)
    @threads :static for k in 3:n-2
        @inbounds for j in 3:n-2
            @simd for i in 3:n-2
                v[i, j, k] = -7.5u[i, j, k] +
                    4 / 3 * (u[i-1, j, k] + u[i+1, j, k] + u[i, j-1, k] + u[i, j+1, k] + u[i, j, k-1] + u[i, j, k+1]) -
                    1 / 12 * (u[i-2, j, k] + u[i+2, j, k] + u[i, j-2, k] + u[i, j+2, k] + u[i, j, k-2] + u[i, j, k+2])
            end
        end
    end
end

function grid(seconds, n = 200)
    u = zeros(n, n, n); v = zeros(n, n, n)
    @threads :static for k in 1:n
        u[:, :, k] .= k / n
    end
    laplacian!(v, u, n); steps = 0; start = time()
    while time() - start < seconds
        laplacian!(v, u, n); steps += 1
    end
    steps * (n - 4)^3 / (time() - start) / 1e6
end

seconds = isempty(ARGS) ? 10.0 : parse(Float64, ARGS[1])
compute(0.2)                                    # compile first
println(nthreads(), " threads: compute ", round(Int, compute(seconds)), " GFlop/s, grid ",
        round(Int, grid(seconds)), " million cells/s")
