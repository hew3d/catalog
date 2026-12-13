<!-- Add one canonical source reference to library.json or plugins.json.
     See PUBLISHING.md. -->

Source reference:

- [ ] The reference is canonical. I checked by hand that the list is
      still sorted and has no duplicates.
- [ ] `hew-cli catalog check <reference>` prints nothing and exits 0.
- [ ] The index names a license, as an SPDX identifier or as
      `LicenseRef-<name>` with a license URL.
- [ ] I publish these items or plugins, or I have the publisher's
      permission to list them.

For a plugin source (`plugins.json`):

- [ ] The packages and icons are files in the source, not release
      downloads.
- [ ] No plugin asks for a `network:` permission, and each one requires
      only plugins that are already listed.
