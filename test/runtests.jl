# Every test file runs inside ONE outer testset. Without it, the first testset that fails
# throws at its end and stops this file, so every testset after it never runs and its
# failures stay hidden. Measured 2026-11-27: a failure in "symbolic limits" (test-core.jl)
# hid two more limits testsets and every file below; run whole, the suite had twice as
# many failures as `Pkg.test()` reported. Inside the outer testset all of them run, and it
# throws once, at the end, with the full count.
#
# The order is deliberate: the 1^∞ family closes test-core.jl because a hung Gruntz call
# is a lost thread (see there). A new test file must be `include`d here, inside the block.

using Test

# Tests that are correct but slow -- most often slow only to COMPILE -- go inside
# `if SLOW_TESTS ... end` in any test file. CI sets CWJS_SLOW_TESTS, so CI runs them every
# time; a local `Pkg.test()` skips them. Run them locally ONCE, just before pushing a PR:
#     CWJS_SLOW_TESTS=1 JULIA_NUM_THREADS=4 julia --project=. -e 'using Pkg; Pkg.test()'
const SLOW_TESTS = haskey(ENV, "CWJS_SLOW_TESTS")
SLOW_TESTS || @info "Skipping the slow tests; set CWJS_SLOW_TESTS=1 to run them (CI does)."

@testset "CalculusWithJuliaSquared" begin
    include("test-core.jl")
    include("package-test.jl")
    include("test-symbolics.jl")
    include("test-symbolic-algebra.jl")
    include("test-numeric-roots.jl")
    include("test-conventional-latex.jl")
    include("test-display.jl")
    include("test-doctests.jl")
    include("test-plots.jl")
end
