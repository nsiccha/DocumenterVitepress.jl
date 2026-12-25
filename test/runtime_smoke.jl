using Test, DocumenterVitepress, DocumenterVitepress.Documenter

# A plugin function whose file lies outside the site, as in an installed package.
struct SmokePlugin <: Documenter.Plugin
    script::String
end
DocumenterVitepress.vitepress_enhance_app(p::SmokePlugin) = [(name = "setup", import_path = p.script)]

@testset "Bundled runtime and current template" begin
    @test strip(read(`$(DocumenterVitepress.nodejs_cmd()) --version`, String)) == "v26.14.0"
    @test strip(read(`$(DocumenterVitepress.npm_cmd()) --version`, String)) == "12.2.3"
    @test strip(read(`$(DocumenterVitepress.npm_cmd()) config get allow-git`, String)) == "root"
    @test strip(read(`$(DocumenterVitepress.npm_cmd()) --allow-git=none config get allow-git`, String)) == "none"
    root = mktempdir(; cleanup=get(ENV, "DOCUMENTERVITEPRESS_TEST_KEEP_SITE", "false") != "true")
    println("RUNTIME_SMOKE_SITE=", joinpath(root, "docs"))
    docs = joinpath(root, "docs")
    DocumenterVitepress.generate_template(docs)
    write(joinpath(docs, "src", "index.md"), raw"""
    # Runtime smoke

    ```@repl
    struct Colored end
    Base.show(io::IO, ::MIME"text/plain", ::Colored) = print(io, "\e[31mred\e[39m")
    Colored()
    ```

    Inline ``x^2 + \alpha`` and display math:

    ```math
    \sum_{k=1}^{n} k = \frac{n(n+1)}{2}
    ```

    A footnote.[^runtime]

    [^runtime]: Footnotes survive the current template.

    ```@raw html
    <span v-pre>{{ untouched }}</span>
    <p><SetupContext /></p>
    ```
    """)
    script = joinpath(mktempdir(), "setup.ts")
    write(script, raw"""
    export function setup({ app, router, siteData }: any) {
      app.component('SetupContext', () => `router.go is a ${typeof router.go} on ${siteData.value.title}`)
    }
    """)
    rm(joinpath(docs, "src", "api.md"); force=true)
    cd(docs) do
        # Fail on engine or peer mismatches; no force/legacy-peer escape hatch.
        run(`$(DocumenterVitepress.npm_cmd()) install --engine-strict --strict-peer-deps`)
        # npm ci removes the previous install and verifies the generated lock.
        run(`$(DocumenterVitepress.npm_cmd()) ci --engine-strict --strict-peer-deps`)
        run(`$(DocumenterVitepress.npm_cmd()) ls --all`)
        makedocs(; root=docs, sitename="Runtime smoke", remotes=nothing,
            pages=["Home" => "index.md"], plugins=[SmokePlugin(script)],
            format=MarkdownVitepress(; repo="github.com/nsiccha/DocsRuntimeFixture.jl",
                devbranch="main", install_npm=false, write_inventory=false))
    end
    files = [joinpath(dir, f) for (dir, _, fs) in walkdir(joinpath(docs, "build")) for f in fs if f == "index.html"]
    @test !isempty(files)
    html = join(read.(files, String))
    metadata = read(joinpath(docs, "build", ".documenter", "public", "siteinfo.js"), String)
    @test metadata == "var DOCUMENTER_CURRENT_VERSION = \"\";\n"
    @test read(joinpath(docs, "build", "1", "siteinfo.js"), String) == metadata
    @test !isfile(joinpath(docs, "build", ".documenter", "public", "versions.js"))
    @test !occursin(r"""<script[^>]+src="[^"]*versions\.js"[^>]*>""", html)
    @test !occursin(r"""<script[^>]+src=""[^>]*>""", html)
    # No earlier Julia fence can have loaded the grammar for this ANSI block.
    @test occursin("repl-prompt-julia", html)
    @test occursin(r"""<span style="[^"]+">red</span>""", html)
    @test occursin("mjx-container", html)
    @test occursin("display=\"true\"", html)
    @test occursin("<svg", html)
    @test occursin("Footnotes survive", html)
    @test length(collect(eachmatch(r"class=\"footnotes-list\"", html))) == 1
    @test occursin("{{ untouched }}", html)
    @test occursin("router.go is a function on Runtime smoke", html)
    println("RUNTIME_SMOKE_SITE=", docs)
end
