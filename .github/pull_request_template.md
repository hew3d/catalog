<!-- Add one canonical source reference to library.json or plugins.json.
     See PUBLISHING.md. -->

Source reference:

- [ ] The reference is canonical. I checked by hand that the list is
      still sorted and has no duplicates.
- [ ] `hew-cli catalog check <reference>` prints no failure lines and
      exits 0. For a plugin it also prints what the plugin may do.
- [ ] The index names a license, as an SPDX identifier or as
      `LicenseRef-<name>` with a license URL.
- [ ] I publish these items or plugins, or I have the publisher's
      permission to list them.

For a plugin source (`plugins.json`):

- [ ] Hew can fetch the packages and icons from the source's own
      address. A GitHub Pages site built from releases passes; a link
      to a release download does not.
- [ ] No plugin asks for a `network:` permission, and each one requires
      only plugins that are already listed.
