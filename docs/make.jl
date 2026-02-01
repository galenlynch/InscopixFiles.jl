using InscopixFiles
using Documenter

DocMeta.setdocmeta!(InscopixFiles, :DocTestSetup, :(using InscopixFiles); recursive=true)

makedocs(;
    modules=[InscopixFiles],
    authors="Galen Lynch <galen@galenlynch.com>",
    sitename="InscopixFiles.jl",
    format=Documenter.HTML(;
        canonical="https://galenlynch.github.io/InscopixFiles.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
    ],
)

deploydocs(;
    repo="github.com/galenlynch/InscopixFiles.jl",
    devbranch="main",
)
