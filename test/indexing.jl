@testset "indexing" begin
    i = Indices([1,2,3,4,5])

    @test issetequal(getindices(i, i)::Indices, i)
    @test view(i, i) === i

    i2 = Indices([1,2,3])
    
    @test issetequal(getindices(i, i2)::Indices, i2)
    @test view(i, i2) === i2
    
    d = zeros(Int64, i)::Dictionary

    @test isequal(getindices(d, i)::Dictionary, d)
    @test issetequal(pairs(getindices(d, i2)::Dictionary), [1=>0, 2=>0, 3=>0])
    @test issetequal(pairs(view(d, i2)::DictionaryView), [1=>0, 2=>0, 3=>0])

    setindices!(d, 1, i2)

    @test issetequal(pairs(d), [1=>1, 2=>1, 3=>1, 4=>0, 5=>0])

    d2 = Dictionary([3,4,2], [2,3,4])

    @test issetequal(pairs(getindices(i, d2)::Dictionary), [4=>3, 2=>4, 3=>2])
    @test issetequal(pairs(view(i, d2)::DictionaryView), [4=>3, 2=>4, 3=>2])

    @test issetequal(pairs(getindices(d, d2)::Dictionary), [2=>0, 3=>1, 4=>1])
    @test issetequal(pairs(view(d, d2)::DictionaryView), [2=>0, 3=>1, 4=>1])

    setindices!(d, 2, d2)
    
    @test issetequal(pairs(d), [1=>1, 2=>2, 3=>2, 4=>2, 5=>0])

    @testset "abstract key types (#97)" begin
        d3 = Dictionary{Any}(["X", "Y"], [1, 2])
        @test getindices(d3, Indices(["X"]))::Dictionary{String, Int} == dictionary(["X" => 1])
        @test getindices(d3, Indices{Any}(["X"]))::Dictionary{Any, Int} == dictionary(["X" => 1])

        d4 = Dictionary{Tuple, Int}([(1, 1), (1, 2)], [1, 2])
        @test getindices(d4, Indices{Tuple}([(1, 1), (1, 2)]))::Dictionary{Tuple, Int} == d4

        d5 = ArrayDictionary{Any}(["X", "Y"], [1, 2])
        @test getindices(d5, Indices{Any}(["Y"]))::Dictionary{Any, Int} == dictionary(["Y" => 2])
    end
end