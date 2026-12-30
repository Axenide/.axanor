---
name: ax-tools
description: Add or maintain offline `skill`, `docs`, and `source` commands for a project's CLI. Use when agents or people need to read the project's agent guide, browse or search documentation, or inspect the source tree shipped in an installed release without a checkout, network, or running application.
---

# Ship documentation through the CLI

Make the installed CLI a reliable source of documentation for its own release. Ship the project's canonical Markdown with the application; do not maintain a second set of help documents by hand.

## Inspect the project first

1. Find the CLI entry point, command dispatch, help conventions, and packaging configuration. Check that `skill` and `docs` are free names. If the CLI has an existing convention for exit status or output, preserve it.
2. Locate the public docs index, topic pages, and canonical agent `SKILL.md`. If the project has no agent guide, write one from its actual workflows and constraints rather than copying this implementation skill into the project.
3. Decide which files are public. Bundle only the intended docs and agent guide, not the entire checkout, internal notes, or credentials.

## Default command contract

In these examples, `tool` stands for the project's CLI name.

| Command | Behavior |
| --- | --- |
| `tool skill` | Print the complete canonical `SKILL.md` verbatim, including front matter. |
| `tool docs` | Print the canonical docs index. The index doubles as the landing page for humans browsing the same tree in a browser, so keep it free of instructions for navigating the documentation itself (see below); working product examples belong in it. |
| `tool docs <topic>` | Print the full Markdown page for a stable topic name, normally its filename without `.md`. Make the agent guide available as `tool docs skill` if that name is free. |
| `tool docs find <query>` | Search the bundled Markdown for literal text, ignoring case. Print matching lines as `topic:line: text`, with 1-based line numbers and deterministic ordering by topic and line. |

List the commands in top-level help and show valid topics in `tool docs --help`. Accept quoted phrases and, if the CLI parser permits it, join unquoted query words with spaces. Reject blank queries and unknown topics. If accepting Markdown link targets such as `api.md#authentication`, document that the command prints the whole page unless section selection is implemented.

Keep successful stdout usable in pipes: no banners, color, pager, or startup logs. Send errors to stderr. Unless the project has an established convention, use exit `0` for success or help, `1` for no matches or an output error, and `2` for invalid usage.

## Separate the agent guide from the reference docs

Two layers, two audiences — do not merge them:

- **Agent guide** (`tool skill`): meta-instructions for agents — how to discover and read the bundled documentation and inspect the bundled source. This is the only place that teaches documentation navigation.
- **Reference docs** (`tool docs <topic>`): the content itself, written for whoever is reading it right now, human in a browser or agent in a terminal. Product usage (how to operate the tool's own domain commands) belongs here; instructions for navigating the documentation itself ("run `tool docs` and check the index", topic-name trivia, offline-bundle mechanics) do not. A command-reference page that documents the `docs`/`source`/`skill` commands as product commands is fine — that is reference, not navigation.

Placement (preferred separation): keep the agent guide **outside** the docs/wiki tree, colocated with the tool's own entrypoint/packaging sources — the code that serves the `skill` command (for example the CLI's main package directory). The docs tree then contains only reference content and publishes verbatim, with no exclusions. Map the `skill` topic explicitly to that file (allowlisted mapping), check reserved-name collisions (`find`, `skill`) either way, keep the repository root clean, and include the guide in the same embedded snapshot through whatever tree its location falls under — verify the exact snapshot path in the built artifact. Only if toolchain embedding constraints force the guide inside the docs tree, fall back to marking it agent-only (metadata or an HTML comment), keeping it out of the human-readable contents/navigation, and excluding it when publishing the wiki. Mention the commands in the project README and top-level help for discoverability; the navigation tutorial itself lives only in the agent guide.

## Keep the docs tree publishable as a human wiki

- Make the docs directory a self-contained tree: plain Markdown, each page starting with a single `#` heading, links relative between pages only (no links escaping the tree except bundled data files such as a JSON schema), and the index page (often `README.md`) as the landing page listing the contents.
- The same tree serves three readers without changes: the installed binary offline, agents via `tool docs`, and humans via a browser. Write pages for the current reader, never assuming a terminal: no "browse this documentation by running..." instructions in reference pages or the index.
- Publishing later should be a configuration step, not a rewrite: any static generator that renders a Markdown folder (MkDocs, GitHub Pages, ...) or a GitHub Wiki (copy the tree, rename the index to `Home.md`) should work as-is, with no exclusions needed when the guide lives outside the tree (the preferred placement above).
- When adding a page, list it in the index contents (there is no agent page in this tree — the guide lives outside it) and keep heading anchors simple (lowercase words and hyphens) so links work across renderers.

## Implementation

- Embed the source docs at build time or include them as versioned package resources. Resolve resources from the installed artifact, never the user's current directory, a source checkout, or a URL.
- Dispatch these commands before starting the application, opening sockets, initializing graphics, or requiring credentials. They should work in a minimal environment.
- Use an allowlisted topic-to-resource mapping or derive one from the bundled manifest. Do not interpret a topic as an arbitrary filesystem path. Check for collisions with reserved names such as `find` and `skill`.
- Use the same bundle for listing, reading, and searching. Prefer a simple line-by-line search to adding a search engine or index for a small Markdown corpus.
- Mention the commands in the project README and top-level help. Keep the navigation tutorial in the project's agent guide so an agent that starts with `tool skill` knows where to go next; do not put documentation-navigation instructions in the docs index or reference pages (see above).

## Let agents inspect the bundled source

Documentation explains intent; sometimes an agent needs the implementation that shipped. Add a read-only `tool source` command backed by a build-time snapshot of the curated source tree. It must read from the installed artifact, never from a working copy, installation directory, or remote repository, so the code it shows is the code the binary contains.

| Command | Behavior |
| --- | --- |
| `tool source list [directory]` | Recursively list bundled entries — files and directories — sorted by path. Omit the directory to start at the root; cap the result and report truncation on stderr. |
| `tool source read <path> [start:end]` | Print one file, or an inclusive 1-based line range. Refuse directories and suggest `list`. Bound the bytes read and the bytes emitted; when output is abbreviated, keep the beginning and end and mark the gap visibly. |
| `tool source search <regex> [directory]` | Search line by line inside a directory and print deterministic `path:line: text` hits. Cap hits and snippet length; skip oversized, binary, unreadable, and non-regular files and count them as skipped. |

Keep the core operations small and closed — `read`, `list`, and `search` over a read-only `fs.FS`-like abstraction — and make the CLI, MCP server, or agent tool a thin adapter over them. Declare the embed where the toolchain can reach the intended tree (for example, at the repository root in Go, where `../` patterns are not allowed), and reuse one embedded filesystem for docs and source where practical instead of embedding the same files twice. Measure the binary before and after; source snapshots commonly add a few percent, but verify rather than assuming.

Bundle with a whitelist: public sources and tests, documentation, and build or install files an agent needs to understand the project. Exclude version-control data, internal notes, generated output, binaries, large graphical assets, dependency checkouts, and anything secret. Anyone with the binary can extract what was embedded, so scan the selected tree for credentials before shipping it.

Treat every path and pattern as untrusted input. Normalize separators, reject absolute paths, backslashes, NUL bytes, and any `..` component instead of cleaning them into a valid-looking path, and clamp lookups to the virtual tree. `list` and `search` should require directories; `read` should require a regular file. Do not follow symlinks out of the snapshot. Keep stdout clean, send truncation and skip notices to stderr, and reuse the project's exit-status convention (typically `0` success, `1` not found or no matches, `2` invalid usage or invalid regex).

Make the capability discoverable. Mention it in top-level help, in the docs index, and in the project's agent guide. The intended agent workflow is: read `tool skill` or `tool docs` for orientation, run `tool source list` to see the tree, narrow with `list <directory>`, locate symbols with `search`, then `read` only the ranges that matter. A flat, sorted listing is enough; do not invent per-file summaries that will drift from the code.

## Verify the release artifact

1. Compare `tool skill`, `tool docs`, and a retrieved topic byte-for-byte against their canonical sources.
2. Check that help makes the commands discoverable. Verify mixed-case and multiword docs search, stable ordering, correct line numbers, empty queries, no matches, and unknown topics. For `source`, verify root and subtree listing, ranged and truncated reads, regex search, invalid regexes, missing files, directory-as-file errors, and path traversal attempts. Ensure tests use stable anchors and error cases rather than freezing the topic list, file inventory, or exact source contents beyond a few known lines.
3. Build or install the artifact as users receive it, then run the commands from an empty directory with no checkout and no running application. Use an offline or minimal environment where practical. Verify that nothing tries to start the application.
4. Audit the `source` snapshot from the built artifact: confirm intended files are present, excluded paths are absent, and no secrets ship. Record the binary size before and after adding the snapshot. Run the project's normal checks and report which artifact was tested and whether it was installed, rather than assuming an existing global executable has been updated.
5. Grep the docs tree for documentation-navigation instructions (`tool docs`, `tool source`, `tool skill` used to *browse the documentation*, bundled/offline framing). Outside the agent guide and the command-reference page, there should be none; confirm intra-docs links are relative, each page starts with one `#` heading, the index contents list every reference page, and the agent guide sits outside the docs tree (or, only if embedding forced colocation, is marked agent-only for exclusion from wiki publishing).
