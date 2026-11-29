# Current alpha installation

Run `install_items.sql` after the Feather Inventory base schema has created the
items table with its unique name index. It installs the current Weapons item,
ammunition and attachment catalog using one transactional batched upsert.
Existing numeric IDs are preserved and definition fields are updated by name.
The server recipe imports this file automatically after downloading Weapons.

Inventory owns ammunition tables. Its packaged
`database/character_ammunition.sql` and startup schema verification supply them.
Weapons keeps one catalog installer. Old alpha rename, retirement and per-item
upgrade scripts have been removed for the clean-database workflow.

Catalog definitions do not enable unaccepted native variants. Weapons admission
policies and replicated startup settings still determine gameplay support.

`data/item_catalog.json` is the canonical item catalog. Generate this installer
with `python scripts/build_item_catalog.py` and verify it with
`python scripts/build_item_catalog.py --check`. CI checks that they agree.

On Weapons startup, Core readiness and Inventory readiness are awaited, then
Inventory's server-only `SynchronizeWeaponCatalog` export validates and applies
the installed catalog in one transaction before Weapons initializes its hosts.
It updates catalog-owned labels, descriptions, limits, weight, use flags,
categories, type and instance mode. These fields follow the installed catalog
on every Weapons start. Change the catalog and regenerate SQL to customize them.
Numeric IDs and owned instances are preserved. SQL failures block Weapons
startup without automatic mutation retries. Inventory's existing item reads
query the database, so no cache reload is required.
