# Licensing rules (GNU GPL v3)

The RSG Framework is released under the GNU General Public License, version 3 or (at your option) any later version. Every session that creates or changes a resource must make sure the licence is applied.

## Every resource has
- `LICENSE` in its root with the full, unmodified GPL v3 text. Copy it from `templates/rsg-template/LICENSE` or https://www.gnu.org/licenses/gpl-3.0.txt. Do not copy `rsg-core/LICENSE` or another resource's file: some have names filled into the "How to Apply" appendix. Never type, shorten or rewrite it. If none is available, say so.
- `license 'GPL-3.0-or-later'` in `fxmanifest.lua`.
- A `## License` section in `README.md` and `DOCS.md` that names GPL-3.0-or-later and links to `LICENSE`.
- A header at the top of each of our own Lua, JS, CSS and HTML source files, in that language's comment syntax (in HTML, after `<!DOCTYPE html>`). JSON locale files take no header.

```lua
-- Copyright (C) <year> <copyright holder>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
```

## Copyright and third-party code
- Keep every existing copyright, author and licence notice. When changing someone else's work, add to the notices, never replace them, and record the change with its date in `CHANGELOG.md`.
- For wholly new files the holder is `RexShackGaming`. If authorship is unclear, ask.
- Never add our header to third-party or vendored files, or change their licence. List them with source and licence under `## Credits` in `README.md`.
- Before copying code or assets in, check their licence. MIT, BSD, Apache-2.0, LGPL (including ox_lib code moved into rsg-core) and GPL-3.0 compatible code can be included with their notices kept. Do not include GPL-2.0-only, Creative Commons NonCommercial or NoDerivatives, proprietary, escrowed or unlicensed code.
- VORP and Feather ports follow the same rule: if the source licence is missing or incompatible, stop and tell the user. The `vorp/` and `feather/` mirrors are reference only.
- Rockstar decompiled scripts are reference for how natives behave. Do not paste their code into a resource.
- Images, fonts, sounds and models keep their own licences. Record source and licence; never claim them as GPL without the right to.
- If a resource already has a different licence (any non-GPL `LICENSE` file or manifest entry), do not overwrite it. Tell the user and ask first.
