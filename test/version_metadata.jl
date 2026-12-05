using Test, DocumenterVitepress, DocumenterVitepress.Documenter

@testset "Version metadata belongs to the build or the deployment" begin
    function metadata_config(base, deploy_url=nothing; ci=nothing, md_output_path=".documenter", stale_siteinfo=false)
        mktempdir() do dir
            dir = realpath(dir)
            mkpath(joinpath(dir, "src"))
            write(joinpath(dir, "src", "index.md"), "# Metadata\n")
            if stale_siteinfo
                mkpath(joinpath(dir, "src", "public"))
                write(joinpath(dir, "src", "public", "siteinfo.js"), "var DOC_SITEINFO = {};\n")
            end
            withenv("CI" => ci) do
                makedocs(; sitename="Metadata", root=dir, remotes=nothing,
                    pages=["index.md"], warnonly=true,
                    format=MarkdownVitepress(;
                        repo="github.com/test/Test.jl", devbranch="main", devurl="dev",
                        deploy_url, md_output_path, build_vitepress=false, write_inventory=false,
                        deploy_decision=Documenter.DeployDecision(; all_ok=!isempty(base), subfolder=base)))
            end
            generated = joinpath(dir, "build", md_output_path)
            siteinfo = joinpath(generated, "public", "siteinfo.js")
            @test isfile(siteinfo)
            if isfile(siteinfo)
                @test read(siteinfo, String) == "var DOCUMENTER_CURRENT_VERSION = \"$base\";\n"
            end
            @test !isfile(joinpath(generated, "public", "versions.js"))
            if stale_siteinfo
                @test read(joinpath(dir, "src", "public", "siteinfo.js"), String) == "var DOC_SITEINFO = {};\n"
            end
            read(joinpath(generated, ".vitepress", "config.mts"), String)
        end
    end

    versions_url(config) = only(match(r"const versionsJs = '([^']*)'", config).captures)

    # Markdown-only development previews need the same authoritative metadata,
    # including when a consumer still carries an obsolete source stub.
    @test versions_url(metadata_config(""; md_output_path="generated", stale_siteinfo=true)) == ""

    # Standalone output has no deployment catalogue, even on a CI worker or
    # when the future publication uses a custom domain.
    for ci in (nothing, "true"), deploy_url in (nothing, "https://example.org/sub/dir/")
        config = metadata_config("", deploy_url; ci)
        @test versions_url(config) == ""
        @test occursin("...versionsHead", config)
        @test !occursin("REPLACE_ME_DOCUMENTER_VITEPRESS_VERSIONS_JS", config)
    end
    for base in ("dev", "stable", "v1.2.3", "previews/PR23")
        for (deploy_url, expected) in ((nothing, "/Test.jl/versions.js"),
                                      ("https://example.org/", "/versions.js"),
                                      ("https://example.org/sub/dir/", "/sub/dir/versions.js"))
            @test versions_url(metadata_config(base, deploy_url)) == expected
        end
    end

    # Real publication postprocessing creates the shared list from the actual
    # staged versions, outside each base. No renderer-made catalogue is needed.
    mktempdir() do root
        for (base, version) in (("dev", "dev"), ("stable", "1.2.3"), ("v1", "1.2.3"))
            mkpath(joinpath(root, base))
            write(joinpath(root, base, "siteinfo.js"), "var DOCUMENTER_CURRENT_VERSION = \"$version\";\n")
            @test !isfile(joinpath(root, base, "versions.js"))
        end
        Documenter.postprocess_before_push(DocumenterVitepress.BaseVersion("v1");
            subfolder="", devurl="dev", deploy_dir=joinpath(root, "v1"), dirname="")
        metadata = read(joinpath(root, "versions.js"), String)
        @test occursin("var DOC_VERSIONS = [\n  \"dev\",\n  \"stable\",\n  \"v1\",\n];", metadata)
        @test occursin("var DOCUMENTER_NEWEST = \"1.2.3\"", metadata)
        @test occursin("var DOCUMENTER_STABLE = \"stable\"", metadata)
    end
end
