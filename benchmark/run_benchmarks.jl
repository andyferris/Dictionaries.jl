# Run the full benchmark suite locally and collect the results in a `DataFrame`:
#
#     julia --project=benchmark benchmark/run_benchmarks.jl
#
# The sizes can be restricted with e.g. `DICTIONARIES_BENCHMARK_SIZES=100,1000`.

using BenchmarkTools
using DataFrames
using Statistics

include("benchmarks.jl")

tune!(SUITE)
results = run(SUITE; verbose=true, seconds=1)

result_df = DataFrame()
for (group, group_results) in pairs(results)
    for (n, n_results) in pairs(group_results)
        for (benchmark, benchmark_results) in pairs(n_results)
            for (datastructure, datastructure_result) in pairs(benchmark_results)
                push!(result_df, (; group, benchmark, n=parse(Int, n), datastructure, time_mean=mean(datastructure_result.times), time_std = std(datastructure_result.times)))
            end
        end
    end
end

result_df
