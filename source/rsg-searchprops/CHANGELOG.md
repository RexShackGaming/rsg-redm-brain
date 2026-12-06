# Changelog

## 3.0.0
- Audit pass (version unchanged): fixed re-searching a prop by sending shifted coords (spacing check), added an hourly cap, fixed `Config.VersionCheck` being undefined so the version checker never ran, fixed money rounding (e.g. 0.29) and float or reversed item min/max, cooldowns now kept per character, alive check, "Already searched" target option, on-foot check, client sync retries until the server is ready, batched expiry sync, license header on versionchecker
- First release: target props, search with a progress bar, cash or item rewards
- Weighted loot tables, per-prop and per-player cooldowns saved in the database
- Automatic database table creation with manual `install.sql` option
- 11 locales (en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru)
