# Hew catalog

The catalog is the list of sources that Hew's "Browse the catalog" view
and its plugin list show. A source is a place where someone publishes
Library items or plugins with an index file, `hew.json`. The catalog
holds links to those sources and generated metadata about them. It holds
no item files, plugin packages or thumbnails; those stay on the
publisher's host.

## Files

On `main`, edited by pull request:

- `library.json`: source references for Library items.
- `plugins.json`: source references for plugins.
- `removed.json`: sources taken out of the catalog.
- `accepted.json`: held plugin versions a maintainer has released.
- `blocked.json`: plugins, or single versions, that Hew must turn off.
- `examples/publish-plugin.yml`: a workflow a plugin author copies to
  publish a plugin source on GitHub Pages from the plugin's releases.

On the `data` branch, generated and never edited by hand:

- `catalog.json`: one entry per listed source (name, author, license,
  item counts, categories, whether the entry is stale) and the contents
  of `removed.json`.
- `sources/<slug>.json`: the source's index as the last build read it.
- `plugin-list.json`: every listed plugin, the versions the build has
  recorded for it, and the blocks.

Hew reads `catalog.json` from
`https://raw.githubusercontent.com/hew3d/catalog/data/catalog.json` and
`plugin-list.json` from
`https://raw.githubusercontent.com/hew3d/catalog/data/plugin-list.json`.
The host caches both for five minutes.

## How listing works

1. The publisher follows [PUBLISHING.md](PUBLISHING.md) and opens a pull
   request that adds one canonical source reference to `library.json` or
   `plugins.json`.
2. The `Check listing` workflow (`check.yml`) runs `hew-cli catalog
   check` on each reference the pull request adds. It finds them by a
   diff against the merge commit's first parent. GitHub can hold the
   run on a pull request from a fork until a maintainer approves it.
3. A maintainer reviews the pull request, confirms the list is still
   sorted with no duplicates, and merges it. For a plugin source the
   maintainer also reads what the check printed for each plugin: its
   permissions and commands.
4. The build workflow runs on every push to `main` and every 6 hours. It
   runs `hew-cli catalog build` and commits the output to `data`. For
   plugins it also opens an issue for each held version.

Both workflows run a released `hew-cli`. Every Hew release from
v1.5.0-pre.4 on publishes it as archives of its own:
`hew-cli-v<version>-macos-universal.tar.gz`, `-linux-x86_64.tar.gz`,
`-linux-aarch64.tar.gz`, `-windows-x64.zip` and `-windows-arm64.zip`,
each with a `.sha256` file beside it that holds `<hex>  <filename>`. A
workflow downloads the Linux x86_64 archive for the version in
`HEW_CLI_VERSION`, now `1.6.0-pre.4`, and verifies the checksum before
it runs anything. To move to a newer `hew-cli`, change `HEW_CLI_VERSION`
in both files. Only a `hew-cli` from a `-pre.` release reads plugin
entries, so the version stays on a `-pre.` release while plugins are a
Preview feature in Hew.

A listed source whose build fails keeps its last good snapshot and is
marked `stale`. A source that fails with no earlier snapshot is left out
of that build.

Hew reads an item from the source's own current index, never from the
catalog's snapshot. The snapshot feeds the catalog view only, so a
publisher's new version does not wait for a catalog build. Plugins are
the exception: Hew installs a plugin only at a version this catalog has
recorded.

## Plugins

A plugin runs code, so the build records each version before Hew offers
it. The record is `plugin-list.json`.

### What the build records

For each git source in `plugins.json` the build resolves the head
commit once and reads `hew.json`, the packages and the icons at that
commit. A web source has no commit, and the build reads the same files
at the source's address. For every plugin entry it compares the id and
version with the record:

- A version already recorded with the same hash is left alone.
- A new version is fetched and checked (the plugin codes under "The
  checks"). One that fails is not recorded, the build prints `plugin
  refused: <code>: <message>`, and the other sources carry on.
- A version that passes is recorded with its source, package path,
  SHA-256, size, permissions and status, and for a git source the
  commit. Hew fetches the package from that commit, or from a web
  source's address, and refuses it if the bytes differ, so a published
  version can never change.

The newest `ok` version of every plugin is fetched again at each build.
A 404, a 410 or different bytes set it to `gone`, and Hew stops
offering it; a later match sets it back to `ok`. Any other failure
changes nothing.

The list keeps the ten newest versions of a plugin, plus the newest
`ok` or `gone` one when it is older than those. The name, description,
author and links come from the newest `ok` version's manifest, in
English where the plugin has English text. The build cuts the name and
the author's name at 64 characters, the description at 500 and the
license at 64, and leaves out a link that is not `https` or is over
2,048 bytes. A list over 4 MiB fails the build, and the message names
the largest plugin entry.

### Held versions

A held version is recorded as `held`, and Hew does not offer it. There
are two ways to be held.

A version that has a window is always held, first version or not; the
paragraph under the table says why. Any other first version of a plugin
is `ok`.

A later version is also held when it can do more than the newest `ok`
or `gone` version:

| Reason | The new version |
|---|---|
| `permission_added` | requires a permission the earlier one did not require, including one that was optional |
| `optional_added` | names an optional permission the earlier one did not have at all |
| `startup_added` | starts with Hew, and the earlier one did not |
| `windows_added` | has windows, and the earlier one had none |
| `command_authority_changed` | has a command whose class or permission differs, in either direction |
| `command_added` | adds a command that changes the model or needs more than its class's default permission |
| `contribution_added` | contributes a kind of thing the earlier one did not |
| `name_changed` | has a different name |
| `activation_reason_changed` | adds or changes its `activationReason` |

Taking something away never holds a version.

**A version that has a window is always held.** If a version's manifest
declares a window (`contributes.windows`), the build holds it as
`declares_window` until a maintainer has read its code and accepted it.
That applies to a plugin's first version and to every version after it,
whether or not anything else changed. A version already accepted stays
listed. The reason: in Chromium-based
browsers the script in a plugin's window can send out what the plugin
reads, and Hew cannot stop it, so someone reads that script before
people are offered it. Expect a first listing with a window to take
longer than one without. A plugin that can do its job with menu items,
commands and print pages, and no window, is not held for this.

The build opens one issue per held version, titled `Held: <id>
<version>`, with the reasons and a line of JSON. To release the
version, add that line to `accepted.json` by pull request:

```json
{ "id": "com.example.tool", "version": "1.2.0", "sha256": "<64 hex digits>" }
```

The next build records the version as `ok`, and later versions are
compared with it. To leave it held, close the issue; the build does not
open a second one. A held version does not count as published, so the
author can publish another one past it, even with a lower number, as
long as it is higher than every released version. That version is
judged against the same earlier one, and once it is `ok` a held version
below it is dropped from the list.

### Blocking

`blocked.json` turns a plugin off in every copy of Hew that has it
installed. An entry without `version` blocks every version of the id:

```json
{
  "id": "com.example.tool",
  "version": "1.2.0",
  "reason": "One sentence a person will read in Hew.",
  "link": "https://example.org/optional-details"
}
```

Hew applies a block when it next reads the list: at start, for a person
with a plugin installed from the list, and otherwise when they open
Settings > Plugins. It shows the reason and the link, turns the plugin
off, and offers another version when one is left. Removing the entry
lifts the block. A source removed with `severity: "critical"` blocks
every plugin recorded under it, with the removal's reason.

`accepted.json` and `blocked.json` are sorted by id and then by
version, with the numbers compared as numbers, and hold no duplicate
entries. `check.yml` fails a pull request that breaks the order, adds an
unknown key, names a bad id or version, or gives a link that is not
`https`. `hew-cli catalog check --catalog .` runs the build's own
validation of the two files; a bad entry in either fails the build.
`check.yml` runs it too. The `hew-cli` named by `HEW_CLI_VERSION`
(1.6.0-pre.4) has `--catalog`; with an older one the step only warns.
After moving the version, check that no warning appears.

### A source that leaves

A source taken out of `plugins.json`, or removed with `severity:
"removed"`, keeps its plugins in the list, marked `listed: false`. Hew
stops offering them, tells a person who has one that it is no longer on
the list, and leaves it running. The id stays with that source, and the
recorded versions are there again if the source is relisted.

### The first build, and a lost list

The build needs the `plugin-list.json` already on `data`. Held
versions, the highest version seen and which source owns an id exist
nowhere else, so a build that cannot read the file fails and publishes
nothing.

Only the first build has no file to read. Run it by hand: Actions >
Build catalog > Run workflow, with `first_plugin_list` ticked. The
workflow refuses the input when `data` already has a list. Until that
run, every build triggered by a push or the schedule fails.

If the file is later lost or damaged, restore it from the history of
`data`. Do not tick the box: a new list releases every held version.

## The checks

`hew-cli catalog check <reference>` reads one source the way the web app
does. It prints one line, `<code>: <message>`, for the first failure of
each kind, and exits 1 if anything failed. A pass is exit status 0 with
no failure lines. For a source of Library items that is no output at
all.

For each plugin the check also prints what the plugin may do, and that
printout is what a maintainer reads in a listing pull request:

```
plugin com.example.tool 1.0.0
  name: Example Tool
  permissions: model.read
  optional permissions: none
  startup: no
  windows: no
  activationReason: none
  commands: com.example.tool.count (read_only, needs model.read)
  contributes: none
  requires: none
```

| Code | Fails when |
|---|---|
| `reference` | The reference does not parse, or is not written in its canonical form. The message gives the canonical form. |
| `index_invalid` | `hew.json` does not parse, is over 4 MB, was written for a newer Hew, or breaks a rule of the format. |
| `license_missing` | The index states no license. |
| `license_format` | The index license, or an item's own license, is neither an SPDX expression (ids such as `CC-BY-4.0`, joined by `AND`, `OR` or `WITH`, with balanced parentheses) nor a `LicenseRef-<name>` backed by an `https` `licenseUrl` on the index. Only the form is checked, not whether an id exists. |
| `file_integrity` | An item does not match its listed SHA-256 and size, a thumbnail is not a PNG, or either answers with an HTTP error. A thumbnail has no hash in the index and is checked for its size limit and PNG signature only. |
| `item_mismatch` | An item does not load as a Hew file, or its id or category differs from its index entry. |
| `ids_unique` | Two entries share an id. |
| `public_https` | A URL, on any redirect hop, is not `https` or does not resolve to a public address. |
| `cors` | A response lacks `Access-Control-Allow-Origin: *` (the exact value `https://app.hew3d.com` also passes). This is checked on the resolve, index, item and thumbnail requests. Publishers should send `*`, because a self-hosted copy of the web app has another origin. |
| `rate_limited` | The host limited the requests. |
| `unreachable` | A request got no answer, or a git host's commit lookup returned no commit. |

A plugin entry has codes of its own. The build runs them on each new
version; the check runs those that need no record.

| Code | Fails when |
|---|---|
| `plugin_duplicate` | Two entries of one source share a plugin id. Both are refused. |
| `plugin_package` | The package cannot be fetched, or its size or SHA-256 differs from the entry. |
| `plugin_invalid` | The package or its manifest does not read. |
| `plugin_entry_mismatch` | The manifest's id or version differs from the entry's. |
| `plugin_id_taken` | The id is recorded under another source. |
| `plugin_reserved_id` | An `org.hew3d.` id comes from a source outside `github:hew3d/`. |
| `plugin_version_changed` | The entry names a recorded version with a different hash. |
| `plugin_version_order` | The version is not higher than the highest one recorded. |
| `plugin_api` | The manifest's `api` is not one this `hew-cli` supports. |
| `plugin_network` | The manifest asks for a `network:` permission. |
| `plugin_requires_unlisted` | The plugin requires an id that is not a listed plugin. |
| `plugin_icon` | The icon is not a PNG, is over 256 KiB, or cannot be fetched. |

`license_missing`, `license_format`, `public_https`, `cors`,
`rate_limited` and `unreachable` apply to a plugin's package and icon as
they do to an item.

For a git source the check resolves the reference to a commit first and
reads the index and every file at that commit. If `GITHUB_TOKEN` is set,
it is sent to `api.github.com`, and nowhere else, to raise GitHub's
request limit.

`catalog check` looks at one source and never at the list files. That a
list is a sorted JSON array without duplicates is checked by
the `check.yml` workflow (it fails the pull request with one error line per
problem before any source is read), by `test/run.sh`, and in review.

## Removal

A source is removed by a pull request that adds an entry to
`removed.json`:

```json
{
  "source": "github:owner/repo",
  "severity": "removed",
  "reason": "One sentence saying why.",
  "link": "https://example.org/optional-details"
}
```

`severity` is `removed` or `critical`. For Library items Hew treats both
the same. For plugins, `critical` also blocks every plugin recorded
under the source ("Blocking" above). The entry matches the source whatever `@<ref>` the list gave. The build
no longer requests a removed source, and it does not appear in `sources`.
Items a person already has from a removed source stay in their Library;
adding and updating from it stop, and Hew shows the reason.

Removal comes from a maintainer decision, for example a license problem,
a source that no longer works, or a report of harmful content. A
publisher can ask for their own source to be removed by opening an issue.

## Checking locally

`test/run.sh` checks that the five list files are well formed, runs the
build on them without network access and, if `actionlint` is installed,
lints the workflows. It needs a preview `hew-cli`, because only a
preview build reads plugin entries: set `HEW_CLI` to the binary from a
`-pre.` release, or `HEW_SOURCE_TREE` to a checkout of Hew, which the
script builds with `HEW_PREVIEW=1`.

`test/workflow-steps.sh` runs the list check, the commit to `data` and
the held-issue step taken from the workflow files, against a local
remote and a stand-in for `gh`. It needs `git` and `jq`.

No workflow runs either script.
