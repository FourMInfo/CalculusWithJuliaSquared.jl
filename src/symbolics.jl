## symbolic gradient/divergence/curl via Symbolics.jl (a hard dependency, reexported)

## The default variables: every variable in the expression or field, sorted by name.
## `Symbolics.get_variables` returns them in an order a reader cannot predict (`x^2 + y^2`
## gives `[y, x]`), which turned `divergence([x^2, y^2, z^2])` into `0`. Upstream used
## SymPy's `free_symbols`, which SymPy.jl sorts by name, so this restores what it did.
_sorted_variables(ex) = sort!(collect(Symbolics.get_variables(ex)); by = string)

## A field with more components than variables in it (a component such as `0` drops its
## variable) cannot pair each component with a variable: ask for them rather than throw
## a `DimensionMismatch` or a wrong-size-Jacobian error that does not say why.
function _check_field_variables(name, F, vars)
    length(vars) == length(F) && return nothing
    n = length(F)
    throw(ArgumentError("`$name` of a $n-component field needs $n variables, but found " *
        "$(length(vars)): $(join(string.(vars), ", ")). Give them in order, e.g. " *
        "`$name(F, [x, y" * (n == 3 ? ", z" : "") * "])`."))
end

"""
    gradient(f)
    gradient(ex, vars)
    gradient(ex)

The gradient.

For a function `f` of a vector, `gradient(f)` returns the gradient as a function of the
point, which takes the point either as separate numbers or as one vector: with
`f(v) = v[1]^2 + v[2]^2`, both `gradient(f)(1, 2)` and `gradient(f)([1, 2])` are `[2, 4]`.

For a symbolic expression `ex`, the symbolic gradient with respect to `vars`. Leave `vars`
out and every variable in `ex` is used, **sorted by name**, as SymPy's `free_symbols`
sorted them upstream. Two consequences: a variable that does not appear in `ex` is left
out, and names sort as text, so `x₁₀` comes before `x₂`. Give `vars` whenever either matters.

```jldoctest
julia> using CalculusWithJuliaSquared

julia> @variables x y;

julia> gradient(x^2 + y^2)
2-element Vector{Num}:
 2x
 2y

julia> gradient(x * y, [x, y])
2-element Vector{Num}:
 y
 x
```

`∇(f)` and `∇(ex)` call this function.

!!! note "These methods are type piracy"
    `gradient` is `ForwardDiff`'s function, and neither `Function` nor `Symbolics.Num` is
    our type. It is benign in the sense set out under *Cautions* in the
    [`CalculusWithJuliaSquared`](@ref) module documentation: every call above throws
    without it (`MethodError`, or with the variables an outright error), so no working
    code changes behaviour.

*Author: John Verzani (CalculusWithJulia.jl); ported to Symbolics by Claude (Anthropic).*
"""
gradient(ex::Symbolics.Num, vars::AbstractArray = _sorted_variables(ex)) =
    Symbolics.gradient(ex, collect(vars))

function divergence(F::Vector{<:Symbolics.Num}, vars = _sorted_variables(F))
    _check_field_variables("divergence", F, vars)
    return sum(Symbolics.derivative.(F, vars))
end

function curl(F::Vector{<:Symbolics.Num}, vars = _sorted_variables(F))
    _check_field_variables("curl", F, vars)
    return curl(Symbolics.jacobian(F, vars))
end


## ---------------------------------------------------------------------------------
## Roots <-> Symbolics: let a symbolic expression or equation stand where `Roots`
## expects a function, so the notes can write
##
##     find_zero(x^3 - x + 1, (-2, -1))        and        find_zero(cos(x) ~ x, (0, 2))
##
## `Roots` ships exactly this for `SymPy` (`RootsSymPyExt`) but not for `Symbolics`, and
## an extension of `Roots` can only be declared inside `Roots` itself. These three methods
## are that extension's mirror image, with `build_function` in place of `lambdify`.
##
## This is TYPE PIRACY, deliberately: neither the functions nor the types are ours. It is
## the benign kind -- every call below throws without it, so no working code can change
## behaviour -- but it is listed in the "Cautions" section of the module docstring. Should
## `Roots` ever ship its own `Symbolics` support, expect a method-overwrite warning on
## load; the fix is to delete this block.
## ---------------------------------------------------------------------------------

# One free variable, or we cannot know which one `find_zero` is solving for.
function _symbolic_callable(ex::Symbolics.Num)
    vars = Symbolics.get_variables(ex)
    length(vars) == 1 || throw(ArgumentError(
        "expected an expression in exactly one variable, got $(length(vars)) in `$ex`. " *
        "Substitute values for the others first, e.g. `substitute(ex, Dict(a => 1))`."))
    Symbolics.build_function(ex, only(vars); expression = Val(false))
end

# `lhs ~ rhs` is solved as `lhs - rhs == 0`, as `RootsSymPyExt` does for `SymPy`.
_symbolic_callable(eq::Symbolics.Equation) =
    _symbolic_callable(Symbolics.Num(eq.lhs - eq.rhs))

const _SymbolicRootInput = Union{Symbolics.Num, Symbolics.Equation}

Roots.Callable_Function(M::Roots.AbstractUnivariateZeroMethod,
                        f::_SymbolicRootInput, p = nothing) =
    Roots.Callable_Function(M, _symbolic_callable(f), p)

Roots.FnWrapper(f::_SymbolicRootInput) = Roots.FnWrapper(_symbolic_callable(f))

"""
    find_zero(ex, x0; kwargs...)
    find_zeros(ex, a, b; kwargs...)
    ZeroProblem(ex, x0)

Solve for the zeros of a **symbolic** expression or `~` equation, wherever `Roots`
expects a function.

```jldoctest
julia> using CalculusWithJuliaSquared

julia> @variables x;

julia> find_zero(x^3 - x + 1, (-2, -1))
-1.324717957244746

julia> find_zero(cos(x) ~ x, (0, 2))
0.7390851332151607

julia> find_zeros(x^2 - 1, -3, 3)
2-element Vector{Float64}:
 -1.0
  1.0
```

The expression must contain **exactly one** free variable, since nothing in the call
names the one being solved for; substitute values for the others first, e.g.
`substitute(ex, Dict(a => 1))`. An equation `lhs ~ rhs` is solved as `lhs - rhs == 0`.

`Roots` ships precisely this for `SymPy` (`RootsSymPyExt`) but has no `Symbolics`
equivalent. These methods are that extension's mirror image, with
`Symbolics.build_function` in place of `lambdify`.

!!! note "These methods are type piracy"
    An extension *of* `Roots` can only be declared inside `Roots` itself, so supplying it
    from here means adding methods to `Roots.Callable_Function`, `Roots.FnWrapper` and
    `Roots.find_zeros` — functions we do not own — dispatching on `Symbolics.Num` and
    `Symbolics.Equation`, types we do not own either. It is benign in the sense set out
    under *Cautions* in the [`CalculusWithJuliaSquared`](@ref) module documentation:
    every call above throws `MethodError` without it, so no working code changes
    behaviour.

    Should `Roots` ever ship its own `Symbolics` support, expect a **method-overwrite
    warning on load**. That is not a bug to work around — the fix is to delete this
    block, because upstream's version supersedes it.

*Author: Claude (Anthropic), written for this study repository at Aron's request.*
"""
Roots.find_zeros(f::_SymbolicRootInput, a, b = nothing; kwargs...) =
    Roots.find_zeros(_symbolic_callable(f), a, b; kwargs...)
