"""
    GenericDictionary{I, T, V <: AbstractVector{T}}

A hash-based dictionary storing its values in a vector of type `V`.

`Dictionary{I, T}` is the alias using the default `V`: `Memory{T}`, or `Vector{T}` on Julia
versions without `Memory`. Any other `V` must support `resize!` for insertion and deletion.
"""
mutable struct GenericDictionary{I, T, V <: AbstractVector{T}} <: AbstractDictionary{I, T}
    const indices::Indices{I}
    values::V # A `Memory` may be longer than needed, see memory.jl

    function GenericDictionary{I, T, V}(inds::Indices{I}, values::V, ::Nothing) where {I, T, V <: AbstractVector{T}}
       @assert length(values) == length(_values(inds))
       return new{I, T, V}(inds, values)
    end
end

@static if isdefined(Core, :Memory)
    const Dictionary{I, T} = GenericDictionary{I, T, Memory{T}}
else
    const Dictionary{I, T} = GenericDictionary{I, T, Vector{T}}
end

"""
    GenericDictionary(inds, values)

Construct a hash-based dictionary which uses the vector `values` as its storage, without
copying it.

# Example

```julia
julia> GenericDictionary(["a", "b"], [1, 2])
2-element GenericDictionary{String, Int64, Vector{Int64}}
 "a" │ 1
 "b" │ 2
```
"""
GenericDictionary(inds, values) = GenericDictionary(Indices(inds), values)
GenericDictionary(inds::Indices, values) = GenericDictionary(inds, vec(collect(values)))
function GenericDictionary(inds::Indices{I}, values::AbstractVector{T}) where {I, T}
    return GenericDictionary{I, T, typeof(values)}(inds, values)
end

"""
    Dictionary{I,T}(;sizehint = 8)

Construct an empty hash-based dictionary. `I` and `T` default to `Any` if not specified. A
`sizehint` may be specified to set the initial size of the hash table, which may speed up
subsequent `insert!` operations.

# Example

```julia
julia> d = Dictionary{Int, Int}()
0-element Dictionary{Int64,Int64}
```
"""
Dictionary(; sizehint = 8) = Dictionary{Any, Any}(; sizehint = sizehint)
Dictionary{I}(; sizehint = 8) where {I} = Dictionary{I, Any}(; sizehint = sizehint)

# `Dictionary{I, T}` is fully parameterized, so it shares these constructors with other backings
function GenericDictionary{I, T, V}(; sizehint = 8) where {I, T, V <: AbstractVector{T}}
    dict = GenericDictionary{I, T, V}(Indices{I}(; sizehint = sizehint), similar(V, (0,)), nothing)
    sizehint!(tokenized(dict), sizehint)
    return dict
end

"""
    Dictionary(indexable)
    Dictionary{I}(indexable)
    Dictionary{I,T}(indexable)

Construct a hash-based dictionary from an indexable input `indexable`, equivalent to
`Dictionary(keys(indexable), values(indexable))`. The input might not be copied.

Note: to construct a dictionary from `Pair`s use the `dictionary` function. See also the
`index` function.

# Examples

```julia
julia> Dictionary(Dict(:a=>1, :b=>2))
2-element Dictionary{Symbol,Int64}
 :a │ 1
 :b │ 2

julia> Dictionary(3:-1:1)
3-element Dictionary{Int64,Int64}
 1 │ 3
 2 │ 2
 3 │ 1 
```
"""
Dictionary(indexable) = Dictionary(keys(indexable), values(indexable))
Dictionary{I}(indexable) where {I} = Dictionary{I}(keys(indexable), values(indexable))
GenericDictionary{I, T, V}(indexable) where {I, T, V <: AbstractVector{T}} = GenericDictionary{I, T, V}(keys(indexable), values(indexable))
GenericDictionary{I, T, V}(indexable::GenericDictionary) where {I, T, V <: AbstractVector{T}} = convert(GenericDictionary{I, T, V}, indexable)

"""
    Dictionary(inds, values)
    Dictionary{I}(inds, values)
    Dictionary{I, T}(inds, values)

Construct a hash-based dictionary from two iterable inputs `inds` and `values`. The first
value of `inds` will be the index for the first value of `values`. The input might not be
copied.

Note: the values of `inds` must be distinct. Consider using `dictionary(zip(inds, values))`
if they are not. See also the `index` function.

# Example

julia> Dictionary(["a", "b", "c"], [1, 2, 3])
3-element Dictionary{String,Int64}
 "a" │ 1
 "b" │ 2
 "c" │ 3

julia> Dictionary{String, Float64}(["a", "b", "c"], [1, 2, 3])
3-element Dictionary{String,Float6464}
 "a" │ 1.0
 "b" │ 2.0
 "c" │ 3.0
"""
function Dictionary(inds, values)
    return Dictionary(Indices(inds), values)
end

function Dictionary(inds::Indices{I}, values) where {I}
    return Dictionary{I}(inds, values)
end

function Dictionary{I}(inds, values) where {I}
    return Dictionary{I}(Indices{I}(inds), values)
end

function Dictionary{I}(inds::Indices{I}, values) where {I}
    if Base.IteratorEltype(values) === Base.EltypeUnknown()
        values = collect(values)
    end
    
    return Dictionary{I, eltype(values)}(inds, values)
end

function GenericDictionary{I, T, V}(inds, values) where {I, T, V <: AbstractVector{T}}
    return GenericDictionary{I, T, V}(Indices{I}(inds), values)
end

function GenericDictionary{I, T, V}(inds::Indices{I}, values) where {I, T, V <: AbstractVector{T}}
    if _holes(inds) != 0
        # TODO instead constructor a vector with holes in it...
        inds = copy(inds)
    end

    iter_size = Base.IteratorSize(values)
    if iter_size isa Union{Base.HasLength, Base.HasShape}
        vs = similar(V, (length(values),))
        @inbounds for (i, v) in enumerate(values)
            vs[i] = v
        end
    else
        vs = Vector{T}()
        for v in values
            push!(vs, v)
        end
    end
    return GenericDictionary{I, T, V}(inds, _convert_values(V, vs), nothing)
end

function GenericDictionary{I, T, V}(inds::Indices{I}, values::AbstractVector) where {I, T, V <: AbstractVector{T}}
    if _holes(inds) != 0
        # TODO instead constructor a vector with holes in it...
        inds = copy(inds)
    end
    return GenericDictionary{I, T, V}(inds, _convert_values(V, values), nothing)
end

"""
    Dictionary(indices, undef::UndefInitializer)

Construct a `Dictionary` from an iterable of `indices`, where the values are
undefined/uninitialized.

# Example

```julia
julia> Dictionary{Int, Float64}([1,2,3], undef)
3-element Dictionary{Int64,Float64}
 1 │ 6.9220016379355e-310
 2 │ 6.9220016379426e-310
 3 │ 6.92200163794736e-310
```
"""
function GenericDictionary{I, T, V}(inds::Indices{I}, ::UndefInitializer) where {I, T, V <: AbstractVector{T}}
    return GenericDictionary{I, T, V}(inds, similar(V, (length(_values(inds)),)), nothing)
end

function Base.convert(::Type{GenericDictionary{I, T, V}}, dict::GenericDictionary) where {I, T, V <: AbstractVector{T}}
    return GenericDictionary{I, T, V}(convert(Indices{I}, keys(dict)), _convert_values(V, _stored_values(dict)), nothing)
end
Base.convert(::Type{GenericDictionary{I, T, V}}, dict::GenericDictionary{I, T, V}) where {I, T, V <: AbstractVector{T}} = dict
Base.convert(::Type{T}, dict::T) where {T <: GenericDictionary} = dict

function Base.copy(dict::GenericDictionary{I, T}) where {I, T}
    vals = _copy_values(dict)
    return GenericDictionary{I, T, typeof(vals)}(copy(keys(dict)), vals, nothing)
end

function Base.deepcopy_internal(dict::GenericDictionary, id::IdDict)
    if haskey(id, dict)
        id[dict]::typeof(dict)
    else
        id[dict] = typeof(dict)(Base.deepcopy_internal(keys(dict), id), Base.deepcopy_internal(_compact_values(dict), id))
    end
end

function Serialization.serialize(s::AbstractSerializer, dict::T) where {T<:GenericDictionary}
    serialize_type(s, T, false)
    serialize(s, keys(dict))
    serialize(s, _compact_values(dict))
end

function Serialization.deserialize(s::AbstractSerializer, T::Type{<:GenericDictionary})
    inds = deserialize(s)
    vals = deserialize(s)
    return T(inds, vals)
end

"""
    dictionary(iter)

Construct a new `AbstractDictionary` from an iterable `iter` of key-value `Pair`s (or other
iterables of two elements, such as a two-tuples). The default container type is
`Dictionary`. If duplicate keys are detected, the first encountered value is retained.

See also the `index` function.

# Examples

```julia
julia> dictionary(["a"=>1, "b"=>2, "c"=>3])
3-element Dictionary{String,Int64}
 "a" │ 1
 "b" │ 2
 "c" │ 3

julia> dictionary(["a"=>1, "b"=>2, "c"=>3, "a"=>4])
3-element Dictionary{String,Int64}
 "a" │ 1
 "b" │ 2
 "c" │ 3

julia> dictionary(zip(["a","b","c"], [1,2,3]))
3-element Dictionary{String,Int64}
 "a" │ 1
 "b" │ 2
 "c" │ 3
```
"""
function dictionary(iter)
    return _dictionary(first, last, Dictionary, iter)
end

# An auto-widening Dictionary constructor
function _dictionary(key, value, ::Type{Dictionary}, iter)
    tmp = iterate(iter)
    if tmp === nothing
        IT = Base.@default_eltype(iter)
        I = Base.promote_op(first, IT)
        T = Base.promote_op(last, IT)
        return Dictionary{I, T}()
    end
    (x, s) = tmp
    i = key(x)
    v = value(x)
    dict = Dictionary{typeof(i), typeof(v)}()
    insert!(dict, i, v)
    return __dictionary(key, value, dict, iter, s)
end

# An auto-widening AbstractDictionary constructor
function __dictionary(key, value, dict, iter, s)
    I = keytype(dict)
    T = eltype(dict)
    tmp = iterate(iter, s)
    while tmp !== nothing
        (x, s) = tmp
        i = key(x)
        v = value(x)
        if !(i isa I) && promote_type(typeof(i), I) != I
            new_inds = copy(keys(dict), promote_type(I, typeof(i)))
            new_dict = similar(new_inds, promote_type(T, typeof(v)))
            copyto!(_stored_values(new_dict), _stored_values(dict))
            (hadtoken, token) = gettoken!(new_dict, i)
            if !hadtoken
                @inbounds settokenvalue!(new_dict, token, v)
            end
            return __dictionary(key, value, new_dict, iter, s)
        elseif !(v isa T) && promote_type(typeof(v), T) != T
            new_dict = copy(dict, promote_type(T, typeof(v)))
            (hadtoken, token) = gettoken!(new_dict, i)
            if !hadtoken
                @inbounds settokenvalue!(new_dict, token, v)
            end
            return __dictionary(key, value, new_dict, iter, s)
        end
        (hadtoken, token) = gettoken!(dict, i)
        if !hadtoken
            @inbounds settokenvalue!(dict, token, v)
        end
        tmp = iterate(iter, s)
    end
    return dict
end

"""
    index(f, iter)

Return a dictionary associating the values `x` of iterable collection `iter` with the key
`f(x)`. If keys are repeated, only the first is kept. Somewhat similar to `unique(f, iter)`

See also the `dictionary` function.

# Examples

```julia
julia> index(first, ["Alice", "Bob", "Charlie"])
3-element Dictionary{Char,String}
 'A' │ "Alice"
 'B' │ "Bob"
 'C' │ "Charlie"

julia> index(iseven, 1:10)
2-element Dictionary{Bool,Int64}
 false │ 1
  true │ 2
```
"""
function index(f, iter)
    _dictionary(f, identity, Dictionary, iter)
end

# indices

Base.keys(dict::GenericDictionary) = getfield(dict, :indices)
_values(dict::GenericDictionary) = getfield(dict, :values)

# The entries of `_values(dict)` in use (including holes), sharing the same storage
_stored_values(dict::GenericDictionary) = _values(dict)

_copy_values(dict::GenericDictionary) = copy(_values(dict))
_convert_values(::Type{V}, values::AbstractVector) where {V} = convert(V, values)

# A copy of the values without the holes
function _compact_values(dict::GenericDictionary)
    out = similar(_values(dict), length(dict))
    for (i, v) in enumerate(dict)
        out[i] = v
    end
    return out
end

# Release the reference held by a deleted slot, where the storage type allows it
_unset!(::AbstractVector, ::Int) = nothing
_unset!(values::Vector, index::Int) = (Base._unsetindex!(values, index); nothing)

Base.vec(dict::GenericDictionary) =
    keys(dict).holes == 0 ? _stored_values(dict) :
    error("Cannot convert `Dictionary` with holes to vector without copying. Use `collect(dict)` instead.")

# tokens

tokenized(dict::GenericDictionary) = _values(dict)

# values

function istokenassigned(dict::GenericDictionary, (_slot, index))
    return isassigned(_values(dict), index)
end

function istokenassigned(dict::GenericDictionary, index::Int)
    return isassigned(_values(dict), index)
end

@propagate_inbounds function gettokenvalue(dict::GenericDictionary, (_slot, index))
    return _values(dict)[index]
end

@propagate_inbounds function gettokenvalue(dict::GenericDictionary, index::Int)
    return _values(dict)[index]
end

issettable(::GenericDictionary) = true

@propagate_inbounds function settokenvalue!(dict::GenericDictionary{<:Any, T}, (_slot, index), value::T) where {T}
    _values(dict)[index] = value
    return dict
end

@propagate_inbounds function settokenvalue!(dict::GenericDictionary{<:Any, T}, index::Int, value::T) where {T}
    _values(dict)[index] = value
    return dict
end

# insertion

isinsertable(::GenericDictionary) = true

function gettoken!(dict::GenericDictionary{I}, i::I) where {I}
    (hadtoken, (slot, index)) = gettoken!(keys(dict), i, (tokenized(dict),))
    return (hadtoken, (slot, index))
end

function deletetoken!(dict::GenericDictionary, (slot, index))
    _unset!(_values(dict), index)
    deletetoken!(keys(dict), (slot, index), (tokenized(dict),))
    return dict
end


function Base.empty!(dict::GenericDictionary)
    resize!(tokenized(dict), 0)
    empty!(keys(dict))

    return dict
end

function Base.filter!(pred, dict::GenericDictionary)
    indices = keys(dict)
    _filter!(token -> pred(@inbounds gettokenvalue(dict, token)), indices, (tokenized(dict),))
    return dict
end

function Base.filter!(pred, dict::PairDictionary{<:Any, <:Any, <:GenericDictionary})
    d = dict.d
    indices = keys(d)
    _filter!(token -> pred(@inbounds gettokenvalue(indices, token) => gettokenvalue(d, token)), indices, (tokenized(d),))
    return dict
end

# Factories

function Base.similar(indices::Indices{I}, ::Type{T}) where {I, T}
    return Dictionary{I, T}(indices, undef)
end

"""
    sort!(dict::AbstractDictionary; kwargs...)

Modify `dict` so that it is sorted by its values. The `kwargs` are the usual ordering
options supported by `sort`. Note that this only works on supported types.

See also `sort`, `sortkeys!` and `sortpairs!`.
"""
function Base.sort!(dict::GenericDictionary; kwargs...)
    inds = keys(dict)
    if inds.holes != 0
        rehash!(inds, length(inds.slots), (tokenized(dict),))
    end
    perm = sortperm(_stored_values(dict); kwargs...)
    iperm = invperm(perm)
    inds.values = @inbounds inds.values[perm]
    inds.hashes = @inbounds inds.hashes[perm]
    @inbounds for i in keys(inds.slots)
        s = inds.slots[i]
        if s > 0
            inds.slots[i] = iperm[s]
        end
    end
    permute!(_stored_values(dict), perm)
    return dict
end

Base.sortperm(dict::AbstractDictionary; kwargs...) = keys(sort(dict; kwargs...))

"""
    sortkeys!(dict::AbstractDictionary; kwargs...)

Modify `dict` so that it is sorted by `keys(dict)`. The `kwargs` are the usual ordering
options supported by `sort`. Note that this only works on supported types.

See also `sortkeys`, `sort!` and `sortpairs!`.
"""
function sortkeys!(dict::GenericDictionary; kwargs...)
    inds = keys(dict)
    if inds.holes != 0
        rehash!(inds, length(inds.slots), (tokenized(dict),))
    end
    perm = sortperm(inds.values; kwargs...)
    iperm = invperm(perm)
    inds.values = @inbounds inds.values[perm]
    inds.hashes = @inbounds inds.hashes[perm]
    @inbounds for i in keys(inds.slots)
        s = inds.slots[i]
        if s > 0
            inds.slots[i] = iperm[s]
        end
    end
    permute!(_stored_values(dict), perm)
    return dict
end

"""
    sortpairs!(dict::AbstractDictionary; kwargs...)

Modify `dict` so that it is sorted by `pairs(dict)`. The `kwargs` are the usual ordering
options supported by `sort`.

See also `sortpairs`,`sort!` and `sortkeys!`.
"""
function sortpairs!(dict::GenericDictionary; by = identity, kwargs...)
    inds = keys(dict)
    if inds.holes != 0
        rehash!(inds, length(inds.slots), (tokenized(dict),))
    end
    vals = _stored_values(dict)
    inds_vals = inds.values
    perm = sortperm(keys(vals); by = i -> by(@inbounds(inds_vals[i]) => @inbounds(vals[i])), kwargs...)
    iperm = invperm(perm)
    inds.values = @inbounds inds.values[perm]
    inds.hashes = @inbounds inds.hashes[perm]
    @inbounds for i in keys(inds.slots)
        s = inds.slots[i]
        if s > 0
            inds.slots[i] = iperm[s]
        end
    end
    permute!(_stored_values(dict), perm)
    return dict
end
