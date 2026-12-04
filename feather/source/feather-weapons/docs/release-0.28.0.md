# Weapons 0.28.0

Pair with Inventory 0.20.0 and Shops 0.6.0; Menu 2.0.0-alpha.12 supplies the
accepted basket controls. Enable canonical purchases for nine verified utilities,
default their supported switches on (explicit replicated zero remains an opt-out),
and retain coordinated Lasso replacement/equipment changes.

Admit Ancient Tomahawk, four Bolas variants, Dynamite, Fire Bottle and Toxic
Moonshine through paid ammunition quantities. No recovery allowance/credit for
these eight unverified return types; existing verified recovery is preserved.
Audit 130 catalog rows, correct 70 display names/descriptions, align shop labels
and recipe seed, and reject definition/catalog name drift during SQL generation.
Keep canonical item identities and all economic/gameplay values unchanged.

Validation: 319 isolated Lua specs, seven JS contracts, generated SQL, paired
Inventory regressions, 74 checkout scenarios and seven recipe checks pass. Jane
confirmed utility commerce, all eight load/draw/consume paths, unload/reload,
selection/restoration, funded resource restart (all eight one at revision 168),
catalog text, aggregate shutdown and Shops smoke 9/9. Improved variants and
unverified recovery remain excluded; no new concurrency certification is claimed.

No new Weapons SQL migration. Existing startup catalog synchronization updates
definitions; do not import seed SQL over a live server. Replace reciprocal CI
pins with verified pushed commits before review/merge. Source, version and notes
are prepared locally; nothing has been committed, pushed or published here.
