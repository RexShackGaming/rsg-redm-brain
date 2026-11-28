# Changelog

## 3.0.0
### Fixed
- Packing up a still could turn cheap fuel into better fuel (wood returned as coal). New `fuel_mix` column
- Stills could get stuck after a recipe or ingredient was removed from the config
- Duplicate or orphaned still props and particle effects when models were still loading
- Stale still data applied after logout
- Two stills could be placed on the same spot while the first was saving
- Events before the stills had loaded could bypass the still limit
- Dead or handcuffed players could use and place stills
- Non-finite amounts from a modified client caused script errors
- Menu opened on the wrong tab display after being closed on another tab
- A failed placement could block further placements until relog
### Improved
- The menu can be dragged by its title bar, remembers its position and re-centres on double-click
- Collect and unload take as much as you can carry
- Still limit is checked before placement starts
- "Check Still" only shows to the owner
- Menu rows only redraw when they change, so clicks aren't lost on refresh
- Enter submits an amount; cancelling the setup progress bar shows a message
- The control-blocking thread only runs while the menu is open
- Removed unused code and CSS, and shared the duplicated menu row logic
