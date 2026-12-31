# Storage management for `Memory`-backed dictionaries. A `Memory` has a fixed size, so the
# dictionary holds one with spare capacity and replaces it when it is full. The number of
# entries in use is the number of slots in the indices; entries beyond that are kept unset.

const MemoryDictionary{I, T} = GenericDictionary{I, T, Memory{T}}

# A `Vector` over the first `n` entries, sharing the same storage
_wrap(mem::Memory, n::Int) = Base.wrap(Array, mem, (n,))

_stored_values(dict::MemoryDictionary) = _wrap(_values(dict), length(_values(keys(dict))))

_copy_values(dict::MemoryDictionary) = _to_memory(eltype(dict), _stored_values(dict))
_convert_values(::Type{Memory{T}}, values::AbstractVector) where {T} = _to_memory(T, values)
_convert_values(::Type{Memory{T}}, values::Memory{T}) where {T} = values

# Copying between `Vector`s supports undefined elements, unlike `Memory{T}(values)`
function _to_memory(::Type{T}, values::AbstractVector) where {T}
    mem = Memory{T}(undef, length(values))
    copyto!(_wrap(mem, length(mem)), values)
    return mem
end

_unset!(values::Memory, index::Int) = (Base._unsetindex!(values, index); nothing)

"""
    MemoryValues(dict)

Resizable vector over the stored values of `dict`, replacing the dictionary's `Memory` as needed.
"""
struct MemoryValues{I, T} <: AbstractVector{T}
    dict::MemoryDictionary{I, T}
end

tokenized(dict::MemoryDictionary) = MemoryValues(dict)

_values(v::MemoryValues) = _values(getfield(v, :dict))

Base.size(v::MemoryValues) = (length(_values(keys(getfield(v, :dict)))),)
Base.IndexStyle(::Type{<:MemoryValues}) = IndexLinear()
Base.isassigned(v::MemoryValues, i::Int) = isassigned(_values(v), i)
@propagate_inbounds Base.getindex(v::MemoryValues, i::Int) = _values(v)[i]
@propagate_inbounds function Base.setindex!(v::MemoryValues, value, i::Int)
    _values(v)[i] = value
    return v
end

function Base.resize!(v::MemoryValues{<:Any, T}, n::Integer) where {T}
    mem = _values(v)
    capacity = length(mem)
    n_old = length(v)
    if n > capacity || (n < n_old && capacity > 32 && n < capacity >> 2)
        _reallocate!(v, n, n + n >> 1 + 8)
    elseif !isbitstype(T)
        for i in n+1:min(n_old, capacity)
            _unset!(mem, i)
        end
    end
    return v
end

Base.empty!(v::MemoryValues) = resize!(v, 0)

function Base.sizehint!(v::MemoryValues, n::Integer)
    n > length(_values(v)) && _reallocate!(v, length(v), n)
    return v
end

@noinline function _reallocate!(v::MemoryValues{<:Any, T}, n::Integer, capacity::Integer) where {T}
    old = _values(v)
    mem = Memory{T}(undef, capacity)
    copyto!(mem, 1, old, 1, min(n, length(old)))
    setfield!(getfield(v, :dict), :values, mem)
    return v
end
