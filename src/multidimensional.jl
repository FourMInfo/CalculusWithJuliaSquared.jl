# helpful bits for working with n ≥ 2

"""
    unzip(vs)
    unzip(v1, v2, ...)
    unzip(r::Function, a, b)

Take a vector of points described by vectors (as returned by, say
`r(t)=[sin(t),cos(t)], r.([1,2,3])`, and return a tuple of collected x
values, y values, and optionally z values.

Wrapper around the `invert` function of `SplitApplyCombine`.

If the argument is specified as a comma separated collection of vectors, then these are combined and passed along.

If the argument is a function and two end points, then the function is
evaluated at points between `a` and `b`; for the univaraite case, the  points are chosen adaptively.

This is useful for plotting when the data is more conveniently
represented in terms of vectors, but the plotting interface requires the x and y values collected.

Examples:
```
using Plots
r(t) = [sin(t), cos(t)]
rp(t) = [cos(t), -sin(t)]
plot(unzip(r, 0, 2pi)...)  # calls plot(xs, ys)

t0, t1 = pi/6, pi/4

p, v = r(t0), rp(t0)
plot!(unzip(p, p+v)...)  # connect p to p+v with line

p, v = r(t1), rp(t1)
quiver!(unzip([p])..., quiver=unzip([v]))
```

Based on `unzip` from the `Plots` package. Implemented through `invert` of `SplitApplyCombine`

Note: for a vector of points, `xs`, each of length `2`, a similar functionality would be `(first.(xs), last.(xs))`. If each point had length `3`, then with `second(x)=x[2]`, a similar functionality would be `(first.(xs), second.(xs), last.(xs))`.

```

"""
unzip(vs::Vector) = Tuple(SplitApplyCombine.invert(vs)) #Tuple([[vs[i][j] for i in eachindex(vs)] for j in eachindex(vs[1])])
function unzip(ws::Array; recursive=false)
    if recursive
        unzip([unzip(ws[:,j]) for j in 1:size(ws)[end]])
    else
        Tuple(SplitApplyCombine.invert(ws))
        #Tuple(eltype(first(ws))[xyz[j] for xyz in ws] for j in eachindex(first(ws)))
    end
end
#unzip(vs) = (A=hcat(vs...); Tuple([A[i,:] for i in eachindex(vs[1])]))
unzip(v,vs...) = unzip([v, vs...])
unzip(r::Function, a, b, n) = unzip(r.(range(a, stop=b, length=n)))
# return (xs, f.(xs)) or (f₁(xs), f₂(xs), ...)
function unzip(f::Function, a, b)
    n = length(f(a))
    if n == 1
        return PlotUtils.adapted_grid(f, (a,b))
    else
        xsys = [PlotUtils.adapted_grid(x->f(x)[i], (a,b)) for i ∈ 1:n]
        xs = sort(vcat([xsys[i][1] for i ∈ 1:n]...))
        return unzip(f.(xs))
    end
end


## ----

"""
   uvec(x)

Helper to find a unit vector.
"""
function uvec(x)
    nm = norm(x)
    nm == 0 && return x
    return x/nm
end


## -----------------------------------


## The numeric gradient; the symbolic gradient is in `symbolics.jl` (Symbolics is a hard dependency).
import ForwardDiff: gradient

gradient(f::Function) = (x, xs...) -> ForwardDiff.gradient(f, vcat(x, xs...))


"""
    curl(F)
    curl(F, vars)

Find curl of a 2 or 3-D vector field.

For a symbolic field `F`, the curl with respect to `vars`. Leave `vars` out and every
variable in `F` is used, sorted by name, as for [`gradient`](@ref). A field such as
`[-y, x, 0]` has no `z` in it, so give the variables: `curl([-y, x, 0], [x, y, z])`.

*Author: John Verzani (CalculusWithJulia.jl); ported to Symbolics by Claude (Anthropic).*
"""
function curl(J::Matrix)
    if size(J) == (2,2)
        _, Nx, My, _ = J
        return Nx - My # a scalar
    elseif size(J) == (3,3)
        _, Nx, Px, My, _, Py, Mz, Nz, _ = J  # the diagonal is the divergence
        return [Py-Nz, Mz-Px, Nx-My] # ∇×VF
    else
        throw(ArgumentError("Wrong size jacobian matrix for a curl"))
    end
end
curl(F::Tuple) = curl(F[1], F[2])
curl(F::Function, pt) = curl(ForwardDiff.jacobian(F, float.(pt)))
curl(F::Function) = (pt, pts...) -> curl(F, vcat(pt, pts...))


"""
    divergence(F)
    divergence(F, vars)

Find divergence of a 3-D vector field.

For a symbolic field `F`, the divergence with respect to `vars`. Leave `vars` out and
every variable in `F` is used, sorted by name, as for [`gradient`](@ref); give them when
a component leaves one out.

*Author: John Verzani (CalculusWithJulia.jl); ported to Symbolics by Claude (Anthropic).*
"""
divergence(F::Tuple) = divergence(F[1], F[2])
divergence(F::Function, pt) = sum(diag(ForwardDiff.jacobian(F, float.(pt))))
divergence(F::Function) = (pt, pts...) -> divergence(F, vcat(pt, pts...))


## Is this a bad idea?
## syntax is a bit heavy with parentheses

struct DelOperator end
const ∇ = DelOperator()

## For symbolic objects, these use `Symbolics.get_variables(ex)` to find variables
## this *may* not be right if sorting isn't as desired, or variables don't
## appear in the formula
(::DelOperator)(f) = return gradient(f)
(::DelOperator)(f::Tuple) = gradient(f[1],f[2])
LinearAlgebra.dot(::DelOperator, F) = divergence(F)
LinearAlgebra.dot(::DelOperator, F, vars) = divergence(F, vars)

LinearAlgebra.cross(::DelOperator, F) = curl(F)
LinearAlgebra.cross(::DelOperator, F, vars) = curl(F, vars)


##
