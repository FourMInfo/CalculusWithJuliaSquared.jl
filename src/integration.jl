## integration.jl

import QuadGK: quadgk


"""
    riemann(f, a, b, n; method="right"

Compute an approximations to the definite integral of `f` over `[a,b]` using an equal-sized partition of size `n+1`.

method: `"right"` (default), `"left"`, `"trapezoid"`, `"simpsons"`, `"ct"`, `"m̃"` (minimum over interval), `"M̃"` (maximum over interval)

Example:
```
f(x) = exp(x^2)
riemann(f, 0, 1, 1000)   # default right-Riemann sums
riemann(f, 0, 1, 1000; method="left")       # left sums
riemann(f, 0, 1, 1000; method="trapezoid")  # use trapezoid rule
riemann(f, 0, 1, 1000; method="simpsons")   # use Simpson's rule
```

"""
function riemann(f::Function, a::Real, b::Real, n::Int; method="right")
    Ms = (left = (f,a,b) -> f(a),
      right= (f,a,b) -> f(b),
      mid  = (f,a,b) -> f(a/2 + b/2),
      m̃    = (f,a,b) -> first(findmin(f, range(a,b;length=10))),
      M̃    = (f,a,b) -> first(findmax(f, range(a,b;length=10))),
      trapezoid = (f,a,b) -> (f(a) + f(b))/2,
      simpsons  = (f,a,b) -> (c = a/2 + b/2;(1/6) * (f(a) + 4*f(c) + f(b))),
      ct = (f,a,b)-> (c = a/2+b/2; (f(a)+f(b))/2 + 1/12 * (f'(b)-f'(a))*(b-a))
      )

    F = Ms[Symbol(method)]
    xs = range(a, b; length=n+1)
    xs′ = zip(Iterators.take(xs, n), Iterators.drop(xs, 1))
    sum(F(f, xᵢ₋₁, xᵢ) * (xᵢ-xᵢ₋₁) for (xᵢ₋₁, xᵢ) ∈ xs′)
    end

"""
    fubini(f, [zs], [ys], xs; rtol=missing, kws...)

Integrate `f` of 1, 2, or 3 input variables.

The zs may depend (x,y), the ys may depend on x

## Examples
```
# integrate over the unit square
fubini((x,y) -> sin(x-y), (0,1), (0,1))

# integrate over a triangle
fubini((x,y) -> 1, (0,identity), (0,1 ))

#
f(x,y,z) = x*y^2*z^3
fubini(f, (0,(x,y) ->  x+ y), (0, x -> x), (0,1))
```


!!! Note
    This uses nested calls to `quadgk`. The use of `hcubature` is recommended, typically after a change of variables to make a rectangular domain. The relative tolerance increases at each nested level.

*Author: John Verzani (CalculusWithJulia.jl); revised by Claude (Anthropic).*
"""
fubini(f, dx; rtol=missing, kws...) = _fubini_quad(f, dx, rtol; kws...)

fubini(f, ys, xs; rtol=missing, kws...) =
    _fubini_quad(x -> _fubini_quad(y -> f(x, y), endpoints(ys, x), rtol),
                 xs, 10*rtol; kws...)

fubini(f, zs, ys, xs; rtol=missing, kws...) =
    _fubini_quad(x -> _fubini_quad(y -> _fubini_quad(z -> f(x, y, z), endpoints(zs, (x, y)),
                                                     100*rtol; kws...),
                                   endpoints(ys, x), 10*rtol),
                 xs, rtol)

# How these are built is about COMPILE time, not the answer (measured 2026-11-27, Julia
# 1.13.4, QuadGK 2.11.3). A first 2-D call compiles for minutes; every later call takes
# about 0.0002 s. Three changes cut that first call (cold, this package loaded):
# the triangle `(0, identity)` 613 s -> 107 s, the unit disk 508 s -> 427 s, a rectangle
# 422 s -> under 1 s:
#   - the nested levels call `quadgk` through this helper, not back through `fubini`;
#   - `endpoints` dispatches on each limit instead of broadcasting an anonymous function
#     over the tuple;
#   - the limits are promoted to one type, so `(0, identity)` does not hand `quadgk` an
#     `Int` and a `Float64` (`quadgk` promotes them itself, so no result changes).
# What remains is not ours to remove: an integrand that calls the caller's `f` inside nested
# `quadgk` closures compiles slowly once this package's dependencies are loaded (the same
# code with only QuadGK loaded: about 2 s). Three nested levels are slow even without them:
# three bare nested `quadgk` calls of the constant 1.0 took 375 s.
# `rtol = missing` means "not given", so `quadgk` uses its own default (`nothing`).
_fubini_quad(f, dx, rtol; kws...) =
    quadgk(f, promote(dx...)...; rtol = rtol === missing ? nothing : rtol, kws...)[1]

# A limit is a number, or a function of the outer variables: `x -> …` for ys,
# `(x, y) -> …` for zs.
_endpoint(a, _) = a
_endpoint(a::Function, x::Tuple) = a(x...)
_endpoint(a::Function, x) = a(x)
endpoints(ys, x) = map(a -> _endpoint(a, x), ys)
