# project-template

A copier template that gives every new project the same workflow, whatever the language.

## Create a project

```sh
uvx copier copy --trust gh:gnantel/project-template my-project
```

The `--trust` flag is needed because the template runs a task (the initial git commit). Copier asks for the project name, description, repository role, language (`python`, `typescript`,
`rust`, `java`), project kind (`library`, `application`, `service`), for TypeScript, the layout (`single`
or `workspace`) and, for Java, whether to use Spring Boot, the layout (`single` or `multi-module`) and the
Maven group id. To skip the questions, pass answers with `--data`:

```sh
uvx copier copy --trust --defaults \
  --data project_name=demo --data project_description="A demo" \
  --data language=python --data project_kind=library \
  gh:gnantel/project-template my-project
```

The new directory is a git repository on `main` with one initial commit. Its
`.copier-answers.yml` records your answers; keep it committed.

## Several languages in one repository

Such a repository has one project per folder under a shared root. Generate the root first, naming each folder and
its language:

```sh
uvx copier copy --trust --data repository_role=root \
  --data folders='{backend: typescript, ingest: python}' \
  gh:gnantel/project-template <repository>
```

The root holds what the repository has only once: Git and lefthook setup, the agent and Claude Code setup, the tools of
every folder's language, and `just` recipes that run across the folders. It has no sources or lint rules of its
own, and its CI is [optional](#optional-ci). Then generate each folder as below. The root's README says how to add
a folder later.

A language alone does not say what a folder needs from the agent and Claude Code setup, so the root also asks which folders
are services (`service_folders`, such as `[backend]`) and, with a Java folder, whether one uses Spring Boot
(`spring_boot`).

## Generate into a folder of a larger repository

With `repository_role=folder` (the default is `standalone`), the project is one folder of a repository that
already has its own Git setup, such as a shared root:

```sh
uvx copier copy --trust --data repository_role=folder gh:gnantel/project-template <repository>/<folder>
```

The template then leaves out what that repository has only once: `lefthook.yml`, `.claude/`, `docs/operational.md`, `.mise.toml` and
the CI workflow, and it creates no repository, commit or hooks. The sections below on Git hooks, agent and
Claude Code setup, CI and GitHub describe standalone projects (a shared root has the same agent and Claude Code
setup, and CI of its own). Run the `just` recipes from the folder, and update it there with
`uvx copier update --trust`.

The folder gets its tools from a `.mise.toml` at the repository root, which a shared root generates. In a
repository without one, you write it, listing the tools of every folder's language. TypeScript installs its packages
and Python applications and services lock their dependencies (`uv.lock`) after the copy and on each update, so they
need that file to exist and to be trusted (`mise trust` at the root). Otherwise they stop with an error instead of
skipping the step: the template never trusts a file it did not generate.

## Day-to-day commands

Every project has a `justfile` with the same entry points, whatever the language:
`just fmt`, `just lint` (check only), `just test` and `just check` (lint + test).
Variants add `just dev` when the project has something to run. Run `just --list`
to see what a project offers.

## Git hooks

Every project gets [lefthook](https://github.com/evilmartians/lefthook) hooks, installed when the project is
generated (`mise exec -- lefthook install`) and identical in every language. They call `just`, through
`mise exec --`, so they work from a GUI git client or any shell where mise is installed but not activated
(`mise` only has to be on PATH). Before each commit, `just fmt-files` formats the staged files and re-stages
them; the recipe ignores file types the language does not format. Before each push, `just check` (lint, then
test) must pass. After cloning a project, run `mise install && mise exec -- lefthook install`.

Each variant's `fmt-files` uses its own formatter: ruff (Python), Biome (TypeScript), `rustfmt` (Rust) and
Spotless with Eclipse JDT (Java). Java's `java-format/format-java.sh` runs Spotless on just the given files, so
they format exactly as `just fmt` does, using the profile in `java-format/eclipse-jdt.prefs`.

The project's `.mise.toml` provides `just`, lefthook and the language's tools, so generating a project needs
[mise](https://mise.jdx.dev).

## Agent setup

Every project gets an `AGENTS.md` skeleton listing its commands and layout. Standalone services also get a
`docs/operational.md` stub for metrics, logging and resilience conventions.

A shared root has an `AGENTS.md` that lists the folders and points to each one's own, and a single
`docs/operational.md` with a section per service folder.

## Claude Code setup

Generated projects include a minimal `CLAUDE.md` shim that imports `@AGENTS.md` (and notes the hooks in
standalone projects and shared roots), plus `.claude/settings.json`: a permission allowlist for the project's
tooling and read-only git, a hook that formats each file Claude edits (`just fmt-files`) and a hook that runs
`just lint` before Claude finishes a turn, both through `mise exec --` like the git hooks, in the checkout
(main or worktree) being worked in. The hooks need `jq`.

Every project enables `coding-standards@personal`. Services also enable `operational-readiness@personal`, and
Spring Boot projects enable `spring-boot@personal`. The settings declare the `personal` marketplace these
plugins come from (GitHub `gnantel/agent-plugins`), and Claude Code registers it once you trust the project
folder. Enabling a plugin doesn't install it: if it isn't on your machine yet, run
`claude plugin install <name>@personal --scope project` from the project.

A shared root has one `.claude/settings.json` for all its folders, combining the permissions and plugins of
every folder's language and answers.

## TypeScript workspace layout

With `typescript_layout=workspace`, the project is a pnpm workspace. The root holds the dev tooling
(`package.json`), the shared compiler options (`tsconfig.base.json`) and the lint configuration, and the sample
sources and test are in a first package, `packages/core` for a library and `packages/app` for an application or
service. The `just` recipes run from the root and cover every package.

To add a package, follow the steps in the project's `AGENTS.md`.

## Java parent POM

Applications and services inherit `com.gerardnantel:toolkit-app-parent` from [java-toolkit](https://github.com/gnantel/java-toolkit),
with or without Spring Boot, so that they all log through Log4j2. Spring Boot libraries inherit
`spring-boot-starter-parent`, and libraries without Spring Boot have no parent: the logging backend is the
application's choice. With `java_layout=multi-module`, `<prefix>-parent` inherits the same parent.

## Java multi-module layout

With `java_layout=multi-module`, the project gets `<prefix>-parent/pom.xml` (packaging `pom`); add modules as
sibling directories. `<prefix>` is the `java_parent_prefix` answer, by default the artifact id.

With Spring Boot, the project also gets a first module beside the parent, `<prefix>-app` for an application or
service and `<prefix>-core` for a library, with the sample sources and tests. The parent lists it in `<modules>`
and holds all the shared build configuration, including packaging the `<concept>.defaults.yaml` files, so every
module you add inherits it. The module's POM holds its dependencies and, for an application or service, the Spring
Boot plugin. The inheritance chain is `spring-boot-starter-parent`, then `toolkit-app-parent` (applications and
services only), then `<prefix>-parent`, then the modules. Without Spring Boot, no module is generated.

`just dev` runs the application module from the repository root.

## Optional CI

For standalone projects and shared roots, the `ci` question (default `false`) adds
`.github/workflows/ci.yml`. For a standalone Python, Rust or TypeScript project, a `lint` job runs `just lint`
first and the `test` job, which needs it, runs `just test`, so a lint failure costs no test
minutes.

A standalone Java project has a single `check` job that runs `just check`, to download from Maven Central as
little as possible. A repository that requires status checks must require `check`.

For a shared root, the workflow has one job per folder, named after the folder, that runs the folder's
`just check`, so a failure shows which folder it is in. A repository that requires status checks must require
every folder's job, so add the job's name there when you add a folder.

## Publish it on GitHub

The template already creates the `main` branch, so only the remote is left. From
the project directory, create the GitHub repository, add it as `origin` and push
`main` in one step:

```sh
gh repo create <owner>/my-project --private --source . --remote origin --push
```

GitHub makes the first pushed branch the default, so `main` becomes the default
branch. If the repository already exists and is empty, add the remote and push
instead:

```sh
git remote add origin git@github.com:<owner>/my-project.git
git push -u origin main
```

## Update a project

From the project directory, with a clean working tree:

```sh
uvx copier update --trust
```

Copier re-applies the template's changes since the version the project was
generated from, using the saved answers. Review and commit the result.
