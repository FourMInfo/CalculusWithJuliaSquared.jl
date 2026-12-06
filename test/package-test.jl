# Test the package utilities
@testset "multidimensional" begin

    xs = [1,2,3]
    ys = [1,2]
    M = ((x,y) -> (x,y)).(xs, ys')
    @test unzip(M, recursive=true)  == ([[1,2,3], [1,2,3]], [[1,1,1], [2,2,2]])



    f(x,y,z) = x*y*z
    f(v) = f(v...)
    @test ∇(f)([1,2,3]) ≈  [2*3, 1*3, 1*2]

    F₁(x,y,z) = [x,y,z]
    F₁(v) = F₁(v...)
    @test  (∇⋅F₁)([1,0,0]) ≈ 3


    F₂(x,y,z) = [-y, x, 0]
    F₂(v) = F₂(v...)
    @test all((∇ × F₂)([1,2,3]) .≈ [0.0, 0.0, 2.0])

end


@testset "derivatives" begin

    f(x) = x^2
    @test secant(f, 0, 1)(1/2) ≈ 1/2
    @test tangent(f, 1/2)(1) ≈ f(1/2) + 2*(1/2)*(1-1/2)

    @test f'(1) ≈ 2
    @test f''(1)  ≈ 2
    @test iszero(f'''(1))

    r(t) = [t, t^2, t^3]
    @test all(r'(1) .≈ [1.0, 2*1, 3*1^2])
end

@testset "integration" begin

    # A rectangle runs the 2-D nesting and compiles in under a second.
    @test fubini((x,y) -> x*y, (0, 1), (0, 2)) ≈ 1

    # Limits that are functions of the outer variable compile for minutes on a cold run, so
    # this is a SLOW test (see runtests.jl). The parallelogram replaced the unit disk
    # (2026-11-27): both limits are functions and the outer interval is negative on the left,
    # as in the disk, at 311 s cold instead of 427 s. The rectangle above covers number limits.
    if SLOW_TESTS
        @test fubini((x,y) -> 1, (x -> x - 1, x -> x + 1), (-1, 1)) ≈ 4
    end

end

@testset "reexports: the house-standard packages arrive with this one (v0.12.0)" begin

    M = @__MODULE__

    # `LaTeXStrings` is carried here because it is house standard across the sibling study
    # repos, and because `Plots` does NOT pass it through -- that is the whole reason
    # `Calculus` used to name it beside this package.
    @test isdefined(M, Symbol("@L_str"))
    @test isdefined(M, :LaTeXString)
    @test L"x^2" isa LaTeXString                     # the macro actually works, not just bound
    @test Symbol("@L_str") ∉ names(Plots)            # the negative that motivates carrying it

    # the rest of the reexport surface, pinned so a dropped `@reexport` is caught
    for s in (:plot, :find_zero, :find_zeros, :norm, :erfc, :airyai, :ClosedInterval)
        @test isdefined(M, s)
    end
    @test isdefined(M, :Num)                          # Symbolics
    @test isdefined(M, :ForwardDiff)                  # exported, not reexported
    @test e == exp(1)

end
