using Dictionaries
using Test

@testset "reverse" begin
    @testset "indices" begin
        inds = Indices([1,2,3])

        @test first(inds) == 1
        @test firstindex(inds) == 1
        @test last(inds) == 3
        @test lastindex(inds) == 3

        @test reverse(inds)::Indices == Indices([3, 2, 1])
        @test Iterators.reverse(inds)::ReverseIndices == Indices([3, 2, 1])

        @test reverse(convert(ArrayIndices, inds))::ArrayIndices == Indices([3, 2, 1])
        @test Iterators.reverse(convert(ArrayIndices, inds))::ReverseIndices == Indices([3, 2, 1])
    end

    @testset "dictionaries" begin
        d = Dictionary([:a, :b], [1, 2])
        rd = Dictionary([:b, :a], [2, 1])

        @test reverse(d)::Dictionary == rd
        @test Iterators.reverse(d)::ReverseDictionary == rd

        @test reverse(ArrayDictionary(d))::ArrayDictionary == rd
        @test Iterators.reverse(ArrayDictionary(d))::ReverseDictionary == rd

        @test first(d) == 1
        @test last(d) == 2
        @test firstindex(d) == :a
        @test lastindex(d) == :b
        #@test d[begin] == 1 # Parsing issues on earlier versions of Julia...
        @test d[end] == 2
    end

    @testset "with holes (#173, #182)" begin
        inds = Indices([1, 2, 3, 4])
        delete!(inds, 4)
        insert!(inds, 5)
        @test collect(inds) == [1, 2, 3, 5]
        @test last(inds) == 5
        @test lastindex(inds) == 5
        @test collect(Iterators.reverse(inds)) == [5, 3, 2, 1]
        @test foldr(vcat, inds; init = Int[]) == [1, 2, 3, 5]

        d = Dictionary{Int32, String}()
        ks = Int32[1:14; 16:26; 45; 34; 35; 15; 36; 37]
        for (i, k) in enumerate(ks)
            insert!(d, k, "v$i")
        end
        for k in (37, 36, 15, 35, 34)
            delete!(d, k)
        end
        insert!(d, 34, "a")
        insert!(d, 35, "b")
        @test length(d) == 28
        @test lastindex(d) == 35
        @test last(d) == "b"
        @test collect(Iterators.reverse(keys(d))) == reverse(collect(keys(d)))
        @test length(collect(Iterators.reverse(d))) == 28
    end

    @testset "setindex!" begin
        d = Dictionary([1, 2], [10, 20])
        r = Iterators.reverse(d)
        @test issettable(r)
        r[1] = 2
        @test d == Dictionary([1, 2], [2, 20])
    end
end
