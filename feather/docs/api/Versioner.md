---
title: "Versioner"
description: "feather-versioner: optional server-only GitHub release checks for Feather resources. Repository policies, pins, channels, config and console commands."
---

# Versioner <Badge type="info" text="Server" />

`feather-versioner` is an optional, server-only release notification service. It compares the `version` in each checked resource's manifest with GitHub releases you configure and prints a short console report. This page covers version `0.1.8`.

Versioner never downloads releases, and never overwrites, starts, stops, restarts or migrates resources. GitHub outages do not affect framework readiness, and release versions do not replace runtime capability and contract checks.

## Installation

```cfg
ensure feather-versioner
```

It can start before or after the resources it checks. A missing resource, or one with no valid manifest version, reports `unknown`. Stopped resources with valid metadata are still compared.

Configuration is read when Versioner starts. Restart it after editing `config.lua`.

## Repository policies

The shipped `config.lua` already maps the first-party Feather resources. Review that list, and remove entries or set `enabled = false` for resources you do not run.

```lua
Config.Resources = {
    ['feather-core'] = {
        repository = 'FeatherFramework/feather-core',
        channel = 'stable'
    },
    ['my-fork'] = {
        repository = 'MyServer/my-fork', -- add 'MyServer' to AllowedOwners
        channel = 'prerelease',
        pin = '1.4.2',
        ignore = { '1.5.0' },
        label = 'My Fork'
    }
}
```

| Field | Default | Description |
| --- | --- | --- |
| `repository` | required | GitHub `owner/name`. Arbitrary URLs are not accepted. |
| `channel` | `'stable'` | `'stable'` skips drafts and prereleases. `'prerelease'` includes both and picks the newest valid version. |
| `pin` | none | Target version. An exact match is `pinned`, lower is `outdated`, higher is `ahead`. |
| `ignore` | none | Versions removed from target selection. |
| `enabled` | `true` | Set `false` to skip this entry. |
| `label` | resource name | Display name in reports. |

Versions must be strict `major.minor.patch`. A leading `v` on release tags is accepted.

## Global settings

| Setting | Default | Description |
| --- | --- | --- |
| `Enabled` | `true` | Allow outbound checks, including manual ones. Status and help still work when `false`. |
| `CheckOnStart` | `true` | Schedule a check on start. |
| `StartupDelaySeconds` | `15` | Delay before the first check, 0 to 3600. |
| `IntervalMinutes` | `720` | Time between periodic checks, 5 to 10080. |
| `ResponseDeadlineSeconds` | `15` | Ignore responses after this many seconds, 1 to 120. |
| `CacheTtlMinutes` | `120` | How long a successful fetch stays fresh, 1 to 10080. |
| `ManualRefreshCooldownSeconds` | `60` | Cooldown for `feather versions check`, 0 to 3600. |
| `MaxBackoffMinutes` | `240` | Longest retry delay, 1 to 10080. |
| `JitterPercent` | `10` | Interval jitter, 0 to 50. |
| `MaxConcurrentRequests` | `2` | Parallel GitHub requests, 1 to 8. |
| `MaxResponseBytes` | `1048576` | Response and cache file size limit. |
| `MaxReleases` | `50` | Releases read per repository, 1 to 100. |
| `MaxReleaseTitleBytes` | `160` | Release title length limit. |
| `ReportCurrent` | `false` | Also print up-to-date resources. |
| `ReportSummary` | `true` | Print status counts. |
| `ConsoleColors` | `true` | Colored console output. |
| `IncludeReleaseTitle` | `true` | Print release titles. |
| `ReportNewerThanPin` | `false` | Also note when a release newer than the pin exists. Does not change the status. |
| `AllowManifestDiscovery` | `false` | Reserved. `true` is rejected. |
| `AllowedOwners` | `{ 'FeatherFramework' }` | GitHub owners Versioner may contact. An empty table allows any valid owner. |
| `CacheFile` | `'versioner-cache.json'` | Cache file inside the Versioner resource. A `.bak` copy is kept beside it. |

Invalid configuration stops automatic checks. Private repositories and tokens are not supported.

## Commands

Server console only:

| Command | Description |
| --- | --- |
| `feather versions` | Print the latest report. |
| `feather versions check` | Check GitHub now. Respects `Enabled`, the cooldown and backoff. |
| `feather versions <resource>` | Print one resource. |
| `feather versions help` | List the commands. |

Report statuses are `current`, `pinned`, `outdated`, `ahead`, `ignored`, `unknown` and `error`. If GitHub is unreachable, Versioner keeps the cached releases, marks them stale and prints the reason.

Versioner has no exports.

## Smoke tests

Run `VersionerContractSmokeTest`, `VersionerSemverSmokeTest`, `VersionerFixtureSmokeTest` and `VersionerCacheAcceptanceSmokeTest` from the server console. They make no HTTP requests. Run `feather versions check` to test the live GitHub path.
