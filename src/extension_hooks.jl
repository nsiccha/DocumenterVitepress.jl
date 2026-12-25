# Extension hooks for `Documenter.Plugin`s to inject npm deps, Vue components,
# theme setup functions, config transforms, and assets into the generated site.
# Defaults are no-ops; `doc.plugins` iterates non-deterministically, so on a key
# clash the last wins.

"""
    vitepress_dependencies(plugin::Documenter.Plugin) -> Dict{String,String}

npm dependencies to merge into the generated `package.json`, just before
`npm install`. Values are npm specifiers: a version range (`"^1.2.3"`), a local
path (`"file:/abs/path"`), a git URL, etc. Default: empty.
"""
vitepress_dependencies(::Documenter.Plugin) = Dict{String,String}()

"""
    vitepress_components(plugin::Documenter.Plugin) -> Vector{@NamedTuple{name::String, import_path::String}}

Vue components to register globally in `theme/index.ts` via `app.component(name, …)`.
`import_path` is anything Vite can resolve (`"my-pkg/Component.vue"`, a relative
path, etc.); `name` should be a valid JS identifier. Default: empty.
"""
vitepress_components(::Documenter.Plugin) = @NamedTuple{name::String, import_path::String}[]

"""
    vitepress_enhance_app(plugin::Documenter.Plugin) -> Vector{@NamedTuple{name::String, import_path::String}}

Functions to call from the theme's `enhanceApp`, for a plugin that needs the Vue
app or the router, for example to run again after each page change. `name` is an
export of the module `import_path` (`"default"` for its default export), which is
anything Vite can resolve, such as the absolute path of a TypeScript file. The
function receives VitePress's context, `{ app, router, siteData }`. As
`enhanceApp` itself, it also runs without a browser while the pages are built;
the theme does not await it. Default: empty.

```julia
DocumenterVitepress.vitepress_enhance_app(::MyPlugin) =
    [(name = "setup", import_path = joinpath(@__DIR__, "setup.ts"))]
```
"""
vitepress_enhance_app(::Documenter.Plugin) = @NamedTuple{name::String, import_path::String}[]

"""
    vitepress_config_transform(plugin::Documenter.Plugin, config::String) -> String

Transform the `config.mts` source, called once per plugin after DocumenterVitepress's
own substitutions. Default: identity. Edits should key off a stable marker rather
than exact whitespace so they survive template changes.
"""
vitepress_config_transform(::Documenter.Plugin, config::String) = config

"""
    vitepress_assets(plugin::Documenter.Plugin) -> Vector{String}

Absolute directory paths whose *contents* are copied into the Vitepress `public/`
directory (a file lands at `public/<filename>`). Missing paths are warned about
and skipped. Default: empty.
"""
vitepress_assets(::Documenter.Plugin) = String[]
