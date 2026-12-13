# Comment conventions by language

Each row gives the language's doc-comment form, how a comment links to other
code, and the guide that owns the convention. Follow the project's existing
form when it differs. Check the guide for the version in use, because forms
change: Java added Markdown doc comments in JDK 23 with
[JEP 467](https://openjdk.org/jeps/467).

| Language | Doc comments | Links to code | Guide |
| --- | --- | --- | --- |
| Lua | `---` annotations such as `---@param name type` and `---@return type` above the function | `---@see symbol` | [LuaCATS annotations](https://luals.github.io/wiki/annotations/) |
| Shell | A `#` header for each file, and for each function that is not short and obvious, listing its globals, arguments, outputs, and return values | No link syntax. Name the file path and function. | [Google Shell Style Guide: Comments](https://google.github.io/styleguide/shellguide.html#s4-comments) |
| Python | `"""` docstrings whose summary line is a command, such as "Return the path." Use `#` comments sparingly. | Sphinx roles such as ``:func:`package.module.name` `` when the project builds docs with Sphinx | [PEP 257](https://peps.python.org/pep-0257/), [PEP 8: Comments](https://peps.python.org/pep-0008/#comments), [Sphinx cross-references](https://www.sphinx-doc.org/en/master/usage/domains/python.html#cross-referencing-python-objects) |
| TypeScript | TSDoc `/** */` with `@param` and `@returns` | `{@link Name}`, `{@link package#Name}`, `{@link https://example.com}` | [TSDoc `{@link}`](https://tsdoc.org/pages/tags/link/) |
| JavaScript | JSDoc `/** */` with `@param` and `@returns` | `{@link Name}` | [JSDoc `{@link}`](https://jsdoc.app/tags-inline-link) |
| Java | `///` Markdown comments on JDK 23 and newer, or `/** */` with HTML | `[List]` and `[String#chars()]` in Markdown, `{@link String#chars()}` in HTML | [JDK 25 documentation comment specification](https://docs.oracle.com/en/java/javase/25/docs/specs/javadoc/doc-comment-spec.html); use the one for the project's JDK |
| Kotlin | KDoc `/** */` with `@param`, `@return`, and `@property` | `[name]`, `[kotlin.reflect.KClass.properties]` | [KDoc links to elements](https://kotlinlang.org/docs/kotlin-doc.html#links-to-elements) |
| Rust | `///` for items, `//!` for the enclosing module or crate | ``[`Vec`]``, ``[`Option::map`]``. Rustdoc reports broken links through the `rustdoc::broken_intra_doc_links` lint. | [Linking to items by name](https://doc.rust-lang.org/rustdoc/write-documentation/linking-to-items-by-name.html), [Rust API Guidelines: Documentation](https://rust-lang.github.io/api-guidelines/documentation.html) |
| Go | `//` comments directly above the declaration, beginning with the declared name | `[Name]`, `[pkg.Name]`, `[*bytes.Buffer]` | [Go Doc Comments](https://go.dev/doc/comment) |
| C and C++ | Doxygen `/** */` or `///` when the project uses Doxygen, otherwise `//` comments | Doxygen links `Class`, `function()`, and `::function` automatically; `\ref` links other names | [Doxygen automatic links](https://www.doxygen.nl/manual/autolink.html), [Google C++ Style Guide: Comments](https://google.github.io/styleguide/cppguide.html#Comments) |

## Strict type checking

These are the strictest settings for languages whose type checking is
optional. Rust, Go, Java, Kotlin, C, and C++ check types in the compiler.

| Language | Strictest settings | Source |
| --- | --- | --- |
| Python | basedpyright with `typeCheckingMode = "all"`, or mypy with `--strict` | [basedpyright type check settings](https://docs.basedpyright.com/latest/configuration/config-files/#type-check-diagnostics-settings), [mypy `--strict`](https://mypy.readthedocs.io/en/stable/command_line.html#cmdoption-mypy-strict) |
| TypeScript | `strict`, plus `noUncheckedIndexedAccess` and `exactOptionalPropertyTypes`, which `strict` does not include | [`strict`](https://www.typescriptlang.org/tsconfig/#strict), [`noUncheckedIndexedAccess`](https://www.typescriptlang.org/tsconfig/#noUncheckedIndexedAccess), [`exactOptionalPropertyTypes`](https://www.typescriptlang.org/tsconfig/#exactOptionalPropertyTypes) |
| Lua | In the Lua language server, keep `type.weakNilCheck` and `type.weakUnionCheck` off, which is their default, turn on `type.checkTableShape`, and raise the `type-check`, `strong`, and `strict` groups to `Error` with `diagnostics.groupSeverity` | [Lua language server settings](https://luals.github.io/wiki/settings/#typechecktableshape), [diagnostic groups](https://luals.github.io/wiki/diagnostics/) |
