# Minimal resizable vector which is neither a `Vector` nor a `Memory`
struct WrappedVector{T} <: AbstractVector{T}
    parent::Vector{T}
end
WrappedVector{T}(::UndefInitializer, dims::Dims{1}) where {T} = WrappedVector{T}(Vector{T}(undef, dims))
Base.size(v::WrappedVector) = size(v.parent)
Base.getindex(v::WrappedVector, i::Int) = v.parent[i]
Base.setindex!(v::WrappedVector, x, i::Int) = (v.parent[i] = x; v)
Base.isassigned(v::WrappedVector, i::Int) = isassigned(v.parent, i)
Base.similar(v::WrappedVector, ::Type{T}, dims::Dims{1}) where {T} = WrappedVector{T}(undef, dims)
Base.resize!(v::WrappedVector, n::Integer) = (resize!(v.parent, n); v)
Base.sizehint!(v::WrappedVector, n::Integer) = (sizehint!(v.parent, n); v)
Base.convert(::Type{WrappedVector{T}}, v::AbstractVector) where {T} = WrappedVector{T}(convert(Vector{T}, v))
Base.convert(::Type{WrappedVector{T}}, v::WrappedVector{T}) where {T} = v

@testset "GenericDictionary" begin
    @testset "Constructors" begin
        vals = [1, 2, 3]
        d = GenericDictionary(['a', 'b', 'c'], vals)
        @test d isa GenericDictionary{Char, Int64, Vector{Int64}}
        @test vec(d) === vals
        @test d == Dictionary(['a', 'b', 'c'], vals)
        @test GenericDictionary(['a', 'b'], (x for x in 1:2)) == Dictionary(['a', 'b'], [1, 2])
        @test GenericDictionary(['a', 'b'], 1:2) isa GenericDictionary{Char, Int64, UnitRange{Int64}}
        @test_throws AssertionError GenericDictionary(['a', 'b'], vals)
        @test_throws AssertionError Dictionary(['a', 'b'], vals)

        @test Dictionary <: GenericDictionary
        @test convert(Dictionary{Char, Int64}, d)::Dictionary{Char, Int64} == d
        @test Dictionary{Any, Float64}(d)::Dictionary{Any, Float64} == d
        @test convert(typeof(d), Dictionary(d))::typeof(d) == d
        @test convert(typeof(d), d) === d
    end

    # A failed insertion must not leave the indices out of sync with the values
    fixed = GenericDictionary([1, 2], 1:2)
    @test_throws MethodError insert!(fixed, 3, 3)
    @test length(fixed) == 2 && !haskey(fixed, 3)

    @testset "Backing $V" for V in (Vector{String}, WrappedVector{String}, typeof(Dictionary{Int, String}()).parameters[3])
        D = GenericDictionary{Int, String, V}
        d = D()
        @test @inferred(gettoken!(D(), 1)) isa Tuple{Bool, Tuple{Int, Int}}
        reference = Dict{Int, String}()
        for i in 1:500
            insert!(d, i, string(i))
            reference[i] = string(i)
        end
        matches(d) = length(d) == length(reference) && all(((k, v),) -> d[k] == v, reference)
        @test matches(d)
        for i in 1:500
            i % 5 == 0 && continue
            delete!(d, i)
            delete!(reference, i)
        end
        @test matches(d)
        delete!(d, 5); delete!(reference, 5) # leave a hole behind
        @test keys(d).holes > 0

        @test matches(copy(d)::D)
        @test matches(deepcopy(d)::D)
        @test matches(convert(GenericDictionary{Any, Any, Vector{Any}}, d))
        @test matches(convert(Dictionary{Any, Any}, d))
        io = IOBuffer()
        serialize(io, (d, d))
        seekstart(io)
        @test all(matches, deserialize(io)::Tuple{D, D})

        copied = copy(d)
        set!(copied, 1, "new")
        copied[10] = "changed"
        @test matches(d)

        for f in (sort!, sortkeys!, sortpairs!)
            sorted = f(copy(d); rev = true)
            @test matches(sorted)
            @test issorted(f === sort! ? collect(sorted) : collect(keys(sorted)); rev = true)
        end

        filter!(x -> length(x) == 3, d)
        filter!(((k, v),) -> length(v) == 3, reference)
        @test matches(d)
        @test isempty(empty!(d))
        insert!(d, 1, "a")
        @test collect(d) == ["a"]
        @test D([1, 2], ["a", "b"])::D == D([1, 2], (x for x in ["a", "b"]))::D
    end

    if isdefined(Core, :Memory)
        @testset "Memory storage" begin
            d = Dictionary{Int, String}(; sizehint = 100)
            mem = getfield(d, :values)::Memory{String}
            for i in 1:100
                insert!(d, i, string(i))
            end
            @test getfield(d, :values) === mem

            vec(d)[1] = "shared"
            @test d[1] == "shared"

            # Spare capacity must not hold references to removed values
            for i in 1:99
                delete!(d, i)
                spare = getfield(d, :values)
                n = length(keys(d).values)
                @test !any(j -> isassigned(spare, j), n+1:length(spare))
            end
            @test length(getfield(d, :values)) < 100
            @test collect(d) == ["100"]

            d = Dictionary(1:30, string.(1:30))
            filter!(==("7"), d)
            @test count(j -> isassigned(getfield(d, :values), j), eachindex(getfield(d, :values))) == 1
            empty!(d)
            @test !any(j -> isassigned(getfield(d, :values), j), eachindex(getfield(d, :values)))

            # `tokenized` can be resized in place alongside the indices, as done by TypedTables
            d = Dictionary([1], [10])
            (_, (_, index)) = gettoken!(keys(d), 2, (tokenized(d),))
            tokenized(d)[index] = 20
            @test d == Dictionary([1, 2], [10, 20])
            @test @inferred(tokenized(d)) isa AbstractVector{Int}
        end
    end
end
