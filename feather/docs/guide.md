---
title: Setup Guide
description: Install a RedM server with the Feather Framework txAdmin recipe on Windows or Linux, then verify Core, lock down dev settings and update safely.
---

# Getting Started

This guide walks a server owner through creating a RedM server and installing Feather with the official txAdmin recipe. You do not need software-development experience to follow it.

## Feather Framework TX Recipe <Badge type="warning" text="alpha" />

The official recipe downloads every Feather resource, writes a `server.cfg` with the correct start order and seeds the database. Core, Character, Economy and the other domain resources create and migrate their own tables the first time the server starts, so there is no SQL to import by hand.

::: warning Alpha software
Feather is in active development. The recipe is a **clean-install bootstrap**, not an upgrade script. Do not run it over an existing server's database.
:::

### Requirements
- Windows or Linux (Ubuntu or Debian recommended)
- **Highly recommended:** [Git](https://git-scm.com/downloads)
- **Windows only:** [Visual C++ Redistributable 2019](https://aka.ms/vs/16/release/VC_redist.x64.exe) or newer
- A [Cfx.re](https://forum.cfx.re/) account and a server key from [Keymaster](https://keymaster.fivem.net/)
- A current "Latest Recommended" FXServer artifact. It must ship Node 22, which `feather-mysql` needs.
	- [Windows](https://runtime.fivem.net/artifacts/fivem/build_server_windows/master/)
	- [Linux](https://runtime.fivem.net/artifacts/fivem/build_proot_linux/master/)
- A MariaDB server. Feather's database layer is tested against MariaDB; MySQL 8 has not been through the same checks.
  - Do not use XAMPP. It has known vulnerabilities when hosted on Windows and ships a very old MariaDB/MySQL.
- OneSync enabled. The recipe turns it on for you.

### Installation Tutorial

#### Windows
1. Create a new base folder (e.g. `C:\MyRedMServer`)
2. Navigate to [runtime.fivem.net/artifacts/fivem/build_server_windows/master](https://runtime.fivem.net/artifacts/fivem/build_server_windows/master/) and download the **Latest Recommended** artifact.
3. Open the downloaded _server.zip_ file and extract the contents to a new folder called `cfx` within your server folder created in step 1 (e.g. `C:\MyRedMServer\cfx`)
4. Double-click `FXServer.exe` to start setup
5. txAdmin opens in your browser. Make sure a PIN is filled in, and click `Link Account`.

   <img src="https://docs.fivem.net/server-setup/windows-step2-2.png" alt="txAdmin setup step" width="849" height="870" loading="lazy" decoding="async">

6. Log in to your account on [Cfx.re](https://forum.cfx.re/) in this tab and then click `Yes, Allow`.
7. Set a password to log in to your server's admin page.

   <img src="https://docs.fivem.net/server-setup/windows-step2-4.png" alt="txAdmin setup step" width="579" height="550" loading="lazy" decoding="async">

8. Click `Next`.

   <img src="https://docs.fivem.net/server-setup/windows-step2-5.png" alt="txAdmin setup step" width="657" height="190" loading="lazy" decoding="async">

9. Type a name for your server and click `Next`
10. Select `Remote URL Template`.
11. Paste the recipe URL into the URL field:
    `https://raw.githubusercontent.com/FeatherFramework/feather-recipe/main/recipe.yaml`
12. Click `Next`
13. Keep the default path and click `Next`
14. Click `Go to Recipe Deployer`
15. Review the recipe and click `Next`. The defaults are correct for a new server.
16. Enter your [Keymaster](https://keymaster.fivem.net/) key under "Before you begin".

   <img src="https://docs.fivem.net/server-setup/windows-step2-12.png" alt="txAdmin setup step" width="872" height="222" loading="lazy" decoding="async">

17. Click "Show/Hide Database options (advanced)"
18. Change Database Name to `feather`
19. Click `Run Recipe`
20. When the recipe finishes, click `Next` again.

   <img src="https://docs.fivem.net/server-setup/windows-step2-13.png" alt="txAdmin setup step" width="779" height="318" loading="lazy" decoding="async">

21. Click `Save & Run Server`. Then [check the install](#check-the-install).

#### Linux
_Assuming you are connected over SSH or otherwise have shell access._
1. Create a new base folder (e.g. `~/MyRedMServer`)
2. Open [runtime.fivem.net/artifacts/fivem/build_proot_linux/master](https://runtime.fivem.net/artifacts/fivem/build_proot_linux/master/) in your browser
    a. Right-click the latest recommended artifact
    b. Click "Copy link address" or similar
3. Create a `cfx` folder inside your base folder and move into it
    ```sh
    cd ~/MyRedMServer
    mkdir cfx
    cd cfx
    ```
4. Download the artifact using the link you copied in step 2
    ```sh
    wget <link_url>
    ```
5. Extract the files
    ```sh
    tar xf fx.tar.xz
    ```
6. Run the startup script
    ```sh
    ./run.sh
    ```
7. Open the txAdmin URL printed in the console. Make sure a PIN is filled in, and click `Link Account`.

   <img src="https://docs.fivem.net/server-setup/windows-step2-2.png" alt="txAdmin setup step" width="849" height="870" loading="lazy" decoding="async">

8. Log in to your account on [Cfx.re](https://forum.cfx.re/) in this tab and then click `Yes, Allow`.
9. Set a password to log in to your server's admin page.

   <img src="https://docs.fivem.net/server-setup/windows-step2-4.png" alt="txAdmin setup step" width="579" height="550" loading="lazy" decoding="async">

10. Click `Next`.

   <img src="https://docs.fivem.net/server-setup/windows-step2-5.png" alt="txAdmin setup step" width="657" height="190" loading="lazy" decoding="async">

11. Type a name for your server and click `Next`
12. Select `Remote URL Template`.
13. Paste the recipe URL into the URL field:
    `https://raw.githubusercontent.com/FeatherFramework/feather-recipe/main/recipe.yaml`
14. Click `Next`
15. Keep the default path and click `Next`
16. Click `Go to Recipe Deployer`
17. Review the recipe and click `Next`. The defaults are correct for a new server.
18. Enter your [Keymaster](https://keymaster.fivem.net/) key under "Before you begin".

   <img src="https://docs.fivem.net/server-setup/windows-step2-12.png" alt="txAdmin setup step" width="872" height="222" loading="lazy" decoding="async">

19. Click "Show/Hide Database options (advanced)"
20. Change Database Name to `feather`
21. Click `Run Recipe`
22. When the recipe finishes, click `Next` again.

   <img src="https://docs.fivem.net/server-setup/windows-step2-13.png" alt="txAdmin setup step" width="779" height="318" loading="lazy" decoding="async">

23. Click `Save & Run Server`. Then [check the install](#check-the-install).

## What the recipe installs

All resources go into `resources/[feather]`. The generated `server.cfg` starts them in this order, and the order matters: each resource waits for the ones it depends on.

| Order | Resources | Role |
| --- | --- | --- |
| Foundation | `feather-loadscreen`, `feather-mysql`, `feather-menu-v2`, `feather-core` | Loading screen, database layer, menus and the Core kernel |
| Services | `feather-audit`, `feather-access`, `feather-economy`, `feather-routing`, `feather-notify` | Audit trail, delegated access, money, routing buckets, notifications |
| World | `feather-world`, `feather-weather`, `feather-pvp`, `feather-toolkit`, `feather-hud`, `feather-chat` | World population, clock and weather, PVP rules, client helpers, HUD, chat |
| Player | `feather-medical`, `feather-character`, `feather-inventory`, `feather-weapons` | Death and recovery, characters, inventory, weapons |
| Organizations | `feather-organizations`, `feather-authority`, `feather-jobs`, `feather-assets`, `feather-property`, `feather-contracts` | Businesses, staff roles, jobs, horses and wagons, property, payable obligations |
| Operations | `feather-admin`, `feather-shops`, `feather-settings`, `feather-versioner` | Admin menu, shops, player settings, release notifications |

`feather-weather` replaces weathersync. Keep exactly one clock and weather provider running.

## Check the install

With the default `warn` log level, a successful start prints nothing from Core. Check the console for manifest, Lua, SQL or Core errors, then run these in the **server console**:

```text
CoreContractSmokeTest
CoreMigrationSmokeTest
CoreRpcSmokeTest
ToolkitServerContractSmokeTest
```

Every check should report `PASS`. With a player connected, run `CoreAccountSmokeTest <serverId>`. After that player has picked and spawned a character, run `CoreSessionSmokeTest <serverId>`.

In the client F8 console, `CoreClientReadinessSmokeTest` and `ToolkitContractSmokeTest` check the client side.

## Before you open to the public

The recipe ships with some development switches that a public server should turn off:

- `Config.DevMode` in `feather-core/config.lua` must be `false` (the default).
- `feather-organizations/config.lua` ships with `DevMode = true`. Set it to `false`.
- Keep `DevMode` off in `feather-economy` and `feather-shops` (both default to `false`).
- Review which resources may create money in `feather-economy/config.lua` (`IssueReasons` and the operator reasons). Each issue also needs a Core policy grant. Development test funding is not a starter-money setting.
- Keep Organizations and Authority authorization enabled, and leave Admin's composite policy provider installed.

## Updating

Core holds live account sessions and every resource's registrations in memory. Restarting Core alone disconnects the resources that depend on it, so always update with a full server restart:

1. Stop new connections and shut the server down cleanly.
2. Back up the database, `server.cfg` and every Feather resource folder.
3. Replace complete resource folders from one coordinated release set. Don't copy individual files over old ones.
4. Start the server, confirm there are no startup errors, and run `CoreContractSmokeTest`.
5. Test character login and logout.

Migrations are ordered and checksummed. Never edit an applied migration, delete rows from the migration ledger, or recreate Core tables by hand.

### Getting help

Ask in our [Discord](https://discord.gg/zBCPbPJGZw) or open an issue on the resource's GitHub repository. Include the resource versions, your FXServer artifact version, your database version, the first relevant console error and the smoke-test output.

### Credits and references
- Inspired and derived from: https://forum.cfx.re/t/how-to-setup-a-redm-server/918850
- Inspired and derived from: https://docs.fivem.net/docs/server-manual/setting-up-a-server-txadmin/
