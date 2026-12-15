# Publishing a source

A source is a folder of `.hew` Library items, plugin packages or both,
plus an index file named `hew.json`. Any host that serves single files
over HTTPS without a login can hold it. The steps for Library items,
with more explanation, are at
<https://hew3d.com/learn/publishing-a-source>. Plugins have a section of
their own below.

`hew-cli` comes with the Hew desktop app. Each Hew release from
v1.5.0-pre.4 on also has it as a download of its own, for macOS, Linux
and Windows, with a `.sha256` checksum file beside each archive.

## 1. Make the items

Save each item from Hew into your Library (Save to Library), then copy
the files into one folder. Every item carries an id that stays the same
when it is published and when someone adds it, so keep editing the same
items when you publish new versions.

## 2. Write the index

Put the items in the folder in any layout (names that start with a dot
are skipped), and run:

```
hew-cli library index ./parts --name "Shop Hardware" --license CC-BY-4.0
```

This writes `hew.json` with the SHA-256 and size of every item, and a
thumbnail for each item in `thumbnails/`. Use `--description`, `--author`
and `--homepage` to fill in the rest. A file that is not a Library item
stops the run, and nothing is written.

A listed source needs a license: an SPDX identifier such as `CC-BY-4.0`,
or `LicenseRef-<name>` together with `--license-url`. `hew-cli catalog check` refuses any other form.

After changing any item, run the command again. To see whether the index
is out of date without writing anything:

```
hew-cli library index ./parts --check
```

Commit or upload the folder, `hew.json` and `thumbnails/` included.

## 3. Host it

- GitHub, GitLab and Codeberg (or any Forgejo or Gitea host): push the
  folder to a public repository. The reference is `github:owner/repo`,
  `gitlab:group/project` or `codeberg:owner/repo`. Add `//<dir>` to name
  a folder inside the repository and `@<ref>` to name a branch or a
  tag. Both work on all of these hosts. The name after `@` cannot
  contain a `/`.
- Any other web host: upload the folder and give the address of
  `hew.json`, for example `web:https://example.org/parts/hew.json`.

The web app reads sources from the browser, so a plain web host must send
the header `Access-Control-Allow-Origin: *` on every file (`hew.json`,
the items and the thumbnails). GitHub, GitLab.com, Codeberg and
gitea.com already send it. Every address must be `https` and public;
redirects are allowed and must stay on `https`.

## 4. Check it

```
hew-cli catalog check github:owner/repo
```

Fix every line it prints. For a source of Library items, no output and
exit status 0 means it passes.
The [README](README.md#the-checks) lists the codes.

## 5. Tell people, or ask to be listed

Listing is optional. Without it, anyone can add your source in Hew: in
the Library, **Add a source…**, then paste the reference. Hew tells them
the source is not in the catalog and has not been checked.

To be listed, open a pull request that adds one canonical reference line
to `library.json`, keeping the list sorted and without duplicates. The
pull request template has a short checklist. A maintainer runs the
checks above and reviews the request.

Listed or not, Hew reads items from your source as it is now, so a new
version reaches people when you publish it. Items are not signed: the
SHA-256 in the index catches a changed or damaged file and does not
prove who published it.

## Publishing a plugin

Plugins are a Preview feature of Hew, and the commands below need the
`hew-cli` from a preview release (a version with `-pre.` in it). A
plugin reaches people through the catalog only: Hew installs a plugin
from a listed source, at a version the catalog has recorded. Someone
with an unlisted plugin installs it from the `.hewplugin` file.

### 1. Build the package

A package is a zip with no compression and `hew-plugin.json` at its top
level. From inside the plugin's folder:

```
zip -0 -r ../publish/tool-1.0.0.hewplugin .
```

The manifest needs a `license`: an SPDX identifier, or a
`LicenseRef-<name>` with `--license-url` given to `library index`. A
listed plugin cannot ask for a `network:` permission, cannot use an id
that starts `org.hew3d.`, and can require only plugins that are listed
too.

To give the plugin an icon, put a PNG of at most 256 KiB beside the
package with the same base name: `tool-1.0.0.png` for
`tool-1.0.0.hewplugin`.

### 2. Host it on GitHub Pages

For a plugin whose repository is on GitHub, attach each package to a
release and let a workflow publish the releases to GitHub Pages. No
package is committed to the repository, and Pages sends
`Access-Control-Allow-Origin: *` on every file.

A release cannot be the source by itself. A person who clicks a release
download gets the file. The web app and Shop Mode fetch a package with
code that runs on Hew's own page, and GitHub redirects a release
download to a host that sends no `Access-Control-Allow-Origin` header,
so the browser blocks that fetch. The download links are also signed and
expire.

Set the workflow up once:

1. Copy [examples/publish-plugin.yml](examples/publish-plugin.yml) to
   `.github/workflows/publish-plugin.yml` on the default branch. Under
   `env`, set `SOURCE_NAME` and `SOURCE_LICENSE`. Leave
   `HEW_CLI_VERSION` as it is.
2. In Settings > Pages, set Source to "GitHub Actions".
3. In Settings > Environments > `github-pages`, under "Deployment
   branches and tags", add a tag rule that matches your release tags,
   for example `v*`. A run started by a release is on a tag, and the
   environment allows only the default branch until the rule is there.

Then publish a release for each version. Attach the package, named
`<name>-<X.Y.Z>.hewplugin`, and the icon if there is one, named
`<name>-<X.Y.Z>.png`. The version in the file name must be the
`version` in the manifest, because the workflow picks the newest package
by its file name. Drafts, pre-releases and assets with any other name
are skipped.

Publishing a release runs the workflow. So does Actions > Publish
plugin > Run workflow, from the default branch. Each run downloads the
packages from every release, writes `hew.json` for the newest version
and deploys the site. Older packages stay on the site, because the
catalog keeps past versions for rollback.

The reference of the source is the address of the index:

```
web:https://<owner>.github.io/<repo>/hew.json
```

Write the host in lowercase and end the address with `/hew.json`. That
is the canonical form, and the check refuses any other.

Settle the address before you ask to be listed. A plugin id belongs to
the first source that publishes it, and a source with another reference
is another source.

### 3. Or write the index yourself

On any other host, or to keep the packages in a git repository, put the
package and its icon in a folder and run:

```
hew-cli library index ./publish --name "Example Tools" --license MIT
```

This writes one `plugins` entry per `.hewplugin` in the folder, with the
id and version from the manifest and the package's SHA-256 and size. A
package that does not read, an icon that is not a PNG or is over the
limit, or two packages with one id stop the run, and nothing is written.
`hew-cli library index ./publish --check` tells you whether the index
still matches the packages and icons.

An index holds one version of a plugin at a time. To publish a new
version, replace the package and run the command again.

Then do one of these:

- Upload the folder to a web host that sends
  `Access-Control-Allow-Origin: *` on every file, as for items. The
  reference is `web:https://example.org/tools/hew.json`.
- Commit the folder to a public repository. The reference is
  `github:owner/repo//publish`, or the form for your host in "3. Host
  it" above. Every version then adds the package's bytes to the
  history; a branch of its own, named with `@<ref>`, or a second
  repository keeps them out of the plugin's source history. Never
  force-push over or delete a commit that held a published version. The
  catalog records the commit, and Hew fetches the package from it.

### 4. Check it and ask to be listed

```
hew-cli catalog check web:https://owner.github.io/repo/hew.json
```

A failure is a line of the form `<code>: <message>`. No such line and
exit status 0 means it passes. The check also prints what each plugin
may do: its permissions, whether it starts with Hew, its windows and
its commands. A maintainer reads the same printout. Then open a pull
request that adds your reference to `plugins.json`, keeping the list
sorted.

### 5. Publish new versions

With the Pages workflow, publish a release that carries the new package.
Otherwise replace the package, run `library index` again, and push or
upload the folder. The catalog builds every six hours and records the
new version, and Hew offers it as an update after that.

- The version must be higher than every version of the plugin already
  published.
- A published version never changes. Hew checks each download against
  the hash the catalog recorded, so changed bytes under an old version
  number are refused. Publish a new version instead.
- A published package stays where it is. With the Pages workflow,
  deleting a release or its package takes the file off the site at the
  next run, and Hew can no longer install that version.
- An id belongs to the first source that publishes it.

A new version is **held** when it can do more than the last one: it
requires or names a new permission, starts with Hew when the last one
did not, adds windows or another kind of contribution, adds a command
that changes the model, changes what an existing command may do, or
changes its name or `activationReason`. A held version is not offered
until a maintainer has looked at it; the catalog opens an issue named
`Held: <id> <version>` where you can follow it. Your first version is
not held, and neither is a version that only takes things away.
