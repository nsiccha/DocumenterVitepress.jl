using Test, Documenter, DocumenterVitepress

@testset "Version metadata belongs to the build or the deployment" begin
    function metadata_config(base, deploy_url=nothing; ci=nothing)
        mktempdir() do dir
            dir = realpath(dir)
            mkpath(joinpath(dir, "src"))
            write(joinpath(dir, "src", "index.md"), "# Metadata\n")
            withenv("CI" => ci) do
                makedocs(; sitename="Metadata", root=dir, remotes=nothing,
                    pages=["index.md"], warnonly=true,
                    format=MarkdownVitepress(;
                        repo="github.com/test/Test.jl", devbranch="main", devurl="dev",
                        deploy_url, build_vitepress=false, write_inventory=false,
                        deploy_decision=Documenter.DeployDecision(; all_ok=!isempty(base), subfolder=base)))
            end
            read(joinpath(dir, "build", ".documenter", ".vitepress", "config.mts"), String)
        end
    end
    versions_url(config) = only(match(r"const versionsJs = '([^']*)'", config).captures)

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
