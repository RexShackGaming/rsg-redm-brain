---
description: "feather-mysql for RedM: install, mysql_connection_string, the @feather-mysql/lib/DB.lua include, DB.query and friends, transactions and error handling."
---

# Database (feather-mysql) <Badge type="info" text="Server" />

`feather-mysql` is the standalone MySQL/MariaDB resource Feather uses for all database access. Your server resource imports one Lua file, `@feather-mysql/lib/DB.lua`, and gets a global `DB` table with a few query functions and real transactions. Values are always sent as bound parameters, never pasted into SQL.

This page documents version `0.3.2`.

## Requirements

- An FXServer artifact with Node 22 (the resource declares `node_version '22'`).
- A MySQL or MariaDB server. The database and user must already exist.
- Transactional tables such as InnoDB if you rely on rollback.

No minimum MySQL or MariaDB version is stated. The automated integration tests run against MariaDB; MySQL 8 and TLS connections need validation on your own staging server.

## Installation

The Feather recipe downloads the release zip and extracts it to `resources/[feather]/feather-mysql`. To install it by hand:

1. Download `feather-mysql.zip` from the [latest release](https://github.com/FeatherFramework/feather-mysql/releases/latest) and extract it so the folder is `resources/[feather]/feather-mysql`. Keep the folder name. The release zip already contains the `node_modules` the resource needs.
2. If you use a source checkout instead of the release zip, install the single dependency inside the folder:

   ```sh
   npm ci --omit=dev --ignore-scripts
   ```

3. In `server.cfg`, set the connection string **before** the `ensure` lines and start `feather-mysql` before anything that uses it:

   ```cfg
   set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database?charset=utf8mb4"

   ensure feather-mysql
   ensure feather-core
   ensure my-resource
   ```

   Percent-encode special characters in the user name or password (`@` is `%40`, `;` is `%3B`).

4. Start the server. You should see:

   ```text
   [feather-mysql] Database reachable.
   [feather-mysql] Bridge self-check OK.
   ```

   If the self-check prints `FAILED`, database calls will not work; the message says why.

### Connection string

`mysql_connection_string` takes a URL as above, or `key=value` pairs separated by `;`:

```cfg
set mysql_connection_string "host=127.0.0.1;port=3306;user=app;password=secret;database=game;charset=utf8mb4;connectionLimit=10;queueLimit=512"
```

| Key | Default | Description |
| --- | --- | --- |
| `host` | `127.0.0.1` | Database host. |
| `port` | `3306` | Database port. |
| `user` | required | Database user. |
| `password` | empty | Database password. |
| `database` | required | Database name. |
| `charset` | `utf8mb4` | Connection character set. |
| `connectionLimit` | `10` | Pool size (1 to 1000). |
| `queueLimit` | `512` | Requests that may wait for a free connection before new ones are refused. |
| `connectTimeout` | `10000` | Connection timeout in ms. |
| `ssl` | `false` | `true` connects with TLS and verifies the server certificate. |

Unknown keys are rejected. Errors never print the connection string.

## Use it in your resource

Add the library to your resource's **server** scripts and declare the dependency so `feather-mysql` starts first:

```lua
-- fxmanifest.lua
fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

dependency 'feather-mysql'

server_scripts {
    '@feather-mysql/lib/DB.lua', -- defines the global DB for this resource
    'server.lua',
}
```

`feather-core` uses exactly this pattern: its manifest lists `'@feather-mysql/lib/DB.lua'` first in `server_scripts` and declares `feather-mysql` under `dependencies`.

Rules:

- `DB.lua` is server-only. Loading it on the client raises an error. Do not put it in `client_scripts` or `shared_scripts`.
- Load it once per resource. It raises an error if `DB` is already defined.
- Importing `DB.lua` is the only supported way to use the resource. See [Provider exports](#provider-exports-internal).

### Where you can call DB

Queries, transactions and `DB.awaitReady` wait by yielding the current coroutine, so they must run inside `CreateThread`, an event handler, a command handler, or an exported function. Code at the top level of a script file is not yieldable and raises `INVALID_CONTEXT`.

```lua
-- Wrong: top level of the file
local row = DB.one('SELECT 1')

-- Right
CreateThread(function()
    local row = DB.one('SELECT 1')
end)
```

In player events, copy `source` into a local before the first `DB` call, because `source` changes once the coroutine yields.

```lua
RegisterNetEvent('my-bank:requestBalance', function()
    local src = source
    local identifier = GetPlayerIdentifierByType(src, 'license')
    if not identifier then return end

    local balance = DB.value('SELECT balance FROM accounts WHERE identifier = ?', identifier)
    TriggerClientEvent('my-bank:balance', src, balance or 0)
end)
```

## Readiness

### DB.isReady

```lua
DB.isReady()
```

Returns `true` if the provider is started and has reached the database since it started. Must be called from a coroutine.

### DB.awaitReady

```lua
DB.awaitReady(timeoutMs)
```

Waits until the database is reachable. Returns `true` when ready, or `false` if `timeoutMs` passed first. With `timeoutMs` set to `nil` it waits indefinitely.

| Parameter | Type | Description |
| --- | --- | --- |
| `timeoutMs` | number or nil | Maximum wait in milliseconds. |

```lua
CreateThread(function()
    if not DB.awaitReady(15000) then
        print('[my-resource] database not reachable')
        return
    end
    -- safe to run startup queries
end)
```

## Queries

Every query function takes the SQL string followed by its parameters as separate arguments.

| Function | Returns | Use for |
| --- | --- | --- |
| `DB.query(sql, ...)` | Array of rows (empty table when none) | `SELECT` returning several rows |
| `DB.one(sql, ...)` | First row, or `nil` | `SELECT` by key |
| `DB.value(sql, ...)` | First column of the first row, or `nil` | `COUNT`, `SUM`, one column |
| `DB.insert(sql, ...)` | The generated id (`0` if the table has none) | `INSERT` |
| `DB.exec(sql, ...)` | Number of affected rows (`0` is a valid success) | `UPDATE`, `DELETE`, DDL |
| `DB.raw(sql, ...)` | Rows for a read, otherwise `{ affectedRows, insertId, warningStatus }` | Statements whose kind you cannot know in advance |

Use the function that matches the statement. `DB.query('UPDATE ...')` runs the update and then raises `RESULT_TYPE`.

```lua
CreateThread(function()
    local items   = DB.query('SELECT id, name FROM items WHERE owner = ?', identifier)
    local account = DB.one('SELECT identifier, balance FROM accounts WHERE identifier = ?', identifier)
    local count   = DB.value('SELECT COUNT(*) FROM items WHERE owner = ?', identifier)
    local id      = DB.insert('INSERT INTO items (owner, name) VALUES (?, ?)', identifier, "O'Brien's hat")
    local changed = DB.exec('UPDATE items SET name = ? WHERE id = ?', 'Renamed', id)

    for _, item in ipairs(items) do print(item.id, item.name) end
end)
```

### Parameters

- Use `?` placeholders. Never build SQL by concatenating values.
- An explicit `nil` binds SQL `NULL`. `false`, `0` and `''` are ordinary values.
- Parameters may be strings, booleans, `nil`, or finite numbers. Integers must be within ±(2^53−1); pass larger ids as strings. Tables and functions are rejected.
- `IN (...)` lists are not expanded. Build the placeholders yourself:

```lua
local function SelectByIds(ids)
    if #ids == 0 then return {} end
    local marks = string.rep('?', #ids, ', ')
    return DB.query(('SELECT id, name FROM items WHERE id IN (%s)'):format(marks), table.unpack(ids, 1, #ids))
end
```

- `text:gsub(...)` returns two values. Wrap it in parentheses, `(text:gsub('a', 'b'))`, or the count is passed as an extra parameter.

### Returned values

| SQL type | Lua value |
| --- | --- |
| `INT`, `BIGINT` within ±(2^53−1), `COUNT(*)` | number |
| `BIGINT` outside that range | string (exact) |
| `DECIMAL`, and `SUM()` of integers | string (exact, never rounded) |
| `FLOAT`, `DOUBLE` | number |
| Dates, times, JSON | string |
| `NULL` | `nil` (the key is absent from the row) |

Store money as `BIGINT` cents. If you use `DECIMAL`, remember it arrives as a string and convert it deliberately with `tonumber()`.

## Transactions

### DB.transaction

```lua
DB.transaction(callback)
```

Runs several statements that must succeed or fail together on one connection.

| Parameter | Type | Description |
| --- | --- | --- |
| `callback` | function | Receives `tx`. Return `true` to commit. Returning `false` or nothing rolls back. |

Returns `true` if committed, `false` if rolled back. Any error inside the callback (a failed `tx.*` call or your own Lua error) prevents the commit, attempts a rollback, and is raised.

`tx` has the same functions as `DB`: `tx.query`, `tx.one`, `tx.value`, `tx.insert`, `tx.exec`, `tx.raw`, plus [`tx.batch`](#tx-batch).

```lua
local ok, committed = pcall(DB.transaction, function(tx)
    local balance = tx.value('SELECT balance FROM accounts WHERE id = ? FOR UPDATE', fromId)
    if not balance or balance < amount then return false end -- roll back
    tx.exec('UPDATE accounts SET balance = balance - ? WHERE id = ?', amount, fromId)
    tx.exec('UPDATE accounts SET balance = balance + ? WHERE id = ?', amount, toId)
    return true -- commit
end)

if not ok then
    print(committed) -- the error table
elseif not committed then
    print('insufficient funds')
end
```

Rules:

- Use `tx.*` inside the callback, not `DB.*`. A `DB.*` call runs on a different connection, is not part of the transaction, and can wait on locks the transaction holds. The library prints a warning naming the file and line.
- Catching a `tx.*` error inside the callback does not save the transaction. It can no longer commit.
- Keep transactions short. Each holds a connection while your Lua runs, and by default one resource may hold at most half the pool. Do not `Wait()` or call other resources inside the callback.
- Do not nest `DB.transaction` in the same coroutine (`NESTED_TRANSACTION`).
- Do not run `START TRANSACTION`, `COMMIT`, `SET autocommit`, `USE` or DDL yourself inside a transaction.

::: tip Deadlock retries
Set `feather_mysql_retry_deadlocks true` to retry automatically after a deadlock or lock-wait timeout, once the rollback is confirmed. A retry runs the **whole callback again**, so only enable it when callbacks have no side effects outside `tx.*` (no events, no writes to shared Lua tables). `feather_mysql_retry_deadlocks_max` (default `3`, range 0 to 20) sets the number of retries. The same switch also retries standalone statements.
:::

### tx.batch

```lua
tx.batch(statements)
```

Runs 1 to 32 independent statements on the transaction's connection in one round trip. Returns one result per statement, shaped like `DB.raw`. The statements cannot use each other's results. Limits: 128 KiB of SQL and 1024 parameters in total. A failing statement stops the batch and the transaction can no longer commit.

| Parameter | Type | Description |
| --- | --- | --- |
| `statements` | table | Array of statements built with `DB.stmt`. |

```lua
local committed = DB.transaction(function(tx)
    local results = tx.batch({
        DB.stmt('SELECT id FROM horses WHERE owner = ?', characterId),
        DB.stmt('SELECT slots FROM stables WHERE character_id = ?', characterId),
    })
    return #results[1] < (results[2][1] and results[2][1].slots or 0)
end)
```

### DB.stmt

```lua
DB.stmt(sql, ...)
```

Builds one statement for `tx.batch` or `DB.batchTransaction`. Use it instead of a bare `{ sql, ... }` table, which cannot reliably keep a `nil` parameter in the middle or at the end.

### DB.batchTransaction

```lua
DB.batchTransaction(statements)
```

Runs an array of `DB.stmt` statements in order inside one transaction, without a callback. All succeed or all roll back. Returns one `DB.raw`-shaped result per statement. A later `SELECT` sees the batch's own earlier writes. Any failure rolls back and raises.

Use `DB.transaction` instead when one statement needs a value from another, such as an insert id.

```lua
local results = DB.batchTransaction({
    DB.stmt('INSERT INTO accounts (owner, balance) VALUES (?, ?)', ownerId, 0),
    DB.stmt('UPDATE accounts SET balance = balance + ? WHERE owner = ?', amount, otherOwnerId),
})
```

## Errors

Failures are raised as tables, so wrap calls in `pcall`. Printing the table gives a readable report including the place in your code. An uncaught error table shows up only as `error object is not a string`.

```lua
local ok, err = pcall(DB.insert, 'INSERT INTO names (identifier, name) VALUES (?, ?)', identifier, name)
if not ok then
    if type(err) == 'table' and err.driverCode == 'ER_DUP_ENTRY' then
        print('name already taken')
    else
        print(err)
    end
end
```

| Field | Description |
| --- | --- |
| `code` | Feather MySQL error code (below). |
| `message` | Readable explanation. |
| `resource` | The calling resource. |
| `method` | The `DB` function that failed. |
| `queryId` | Request number, for matching log lines. |
| `driverCode` | Database driver code, such as `ER_DUP_ENTRY` or `ER_LOCK_DEADLOCK`. |
| `sqlState` | SQLSTATE from the database. |
| `outcome` | What to assume about the database (below). |
| `traceback` | Where in your code the call was made. |
| `rollbackConfirmed` | Transactions: whether the rollback was acknowledged. |
| `rollbackError` | Transactions: what went wrong during rollback. |

**Outcome**

| `outcome` | Meaning |
| --- | --- |
| `not_executed` | Never sent (queue full, provider unavailable, bad argument). Safe to retry later. |
| `failed` | The database rejected the statement. Nothing was applied by it. |
| `rolled_back` | A transaction was abandoned and will not commit. |
| `executed` | It ran, but the result did not match the function used (for example `DB.query` on an `UPDATE`). Do not retry. |
| `unknown` | Timeout, disconnect or provider stop. It may or may not have applied. Do not blindly retry a write; use an idempotency key. |

**Codes**: `INVALID_ARGUMENT`, `INVALID_CONTEXT`, `INVALID_CALLER`, `UNAVAILABLE`, `CONFIG_ERROR`, `DATABASE_ERROR`, `RESULT_TYPE`, `QUERY_TIMEOUT`, `POOL_EXHAUSTED`, `RESOURCE_STOPPED`, `BRIDGE_ERROR`, `WATCHDOG_TIMEOUT`, and for transactions `TRANSACTION_TIMEOUT`, `TRANSACTION_CLOSED`, `TRANSACTION_OWNER`, `TRANSACTION_BUSY`, `TRANSACTION_LIMIT`, `NESTED_TRANSACTION`, `LUA_ERROR`.

## Configuration convars

All optional. They are read at startup; the Lua retry settings and development warnings are also read live.

| Convar | Default | Description |
| --- | --- | --- |
| `feather_mysql_query_timeout_ms` | `30000` | Deadline for one query, queue wait included. |
| `feather_mysql_transaction_timeout_ms` | `10000` | Deadline for a transaction's work. COMMIT/ROLLBACK get their own window. |
| `feather_mysql_cleanup_timeout_ms` | `5000` | Deadline for resetting a connection after use. |
| `feather_mysql_max_transactions_per_resource` | half the pool | Open transactions one resource may hold. `0` removes the limit. |
| `feather_mysql_retry_deadlocks` | `false` | Retry statements and whole transactions after a deadlock or lock-wait timeout. |
| `feather_mysql_retry_deadlocks_max` | `3` | Retries after the first attempt, 0 to 20. |
| `feather_mysql_devmode` | `false` | Turn on all logging below by default and report every misused call. Leave off in production. |
| `feather_mysql_slow_query_ms` | `200` | Log requests at or above this duration. `0` disables. |
| `feather_mysql_slow_transaction_ms` | `1000` | Log transactions at or above this duration. `0` disables. Errors always log. |
| `feather_mysql_log_queries` | `false` | Log every request (metadata only). |
| `feather_mysql_log_transactions` | `false` | Log every transaction event. |
| `feather_mysql_log_sql` | `false` | Include SQL text in logs. |
| `feather_mysql_max_error_logs_per_second` | `20` | Cap on error log lines per second. `0` removes the cap. |
| `feather_mysql_error_detail` | `false` | Add the database's own error message to errors as `detail`. It can contain values. |

Bound parameters and the connection string are never logged by default. `feather_mysql_log_sql` and `feather_mysql_error_detail` can expose values, so keep them off in production.

## Provider exports (internal)

`feather-mysql` registers these exports, which `lib/DB.lua` uses to talk to the provider:

| Export | Used by |
| --- | --- |
| `ReadyV1(callback)` | `DB.isReady`, `DB.awaitReady` |
| `ExecuteV1(method, sql, parameters, callback)` | `DB.query`, `DB.one`, `DB.value`, `DB.insert`, `DB.exec`, `DB.raw` |
| `BeginTransactionV1(callback)` | `DB.transaction` |
| `TransactionQueryV1(id, method, sql, parameters, callback)` | `tx.*` query functions |
| `TransactionBatchV1(id, statements, callback)` | `tx.batch` |
| `FinishTransactionV1(id, commit, callback)` | Commit or rollback at the end of `DB.transaction` |

::: warning Not a stable API
These exports are an internal protocol, not a public contract. They deliver results asynchronously to a callback rather than returning a value, and `DB.lua` adds parameter packing, waiting, a watchdog and error formatting on top. Call `DB.*` from your resource instead of calling them directly.
:::

To expose data to other resources, keep the SQL inside your resource and export your own domain functions that call `DB.*`.

## Diagnostics

- `feather_mysql_diagnostics` (server console) prints pool, queue, transaction and counter state as JSON, including `health` (`starting`, `connected`, `degraded` or `unavailable`) and latency percentiles. Latency is reported separately for waiting on a free connection (`acquireMs`), running the statement (`executeMs`) and resetting the connection afterwards (`cleanupMs`), each with `count`, `p50`, `p95` and `p99`.
- Slow queries and every error are logged with the calling resource, method, duration, `driverCode`, `sqlState` and `outcome`.

## Limits

- One statement per call. Multi-statement SQL and stored procedures that return several result sets are not supported. Results are held in memory, not streamed.
- A statement the server cannot prepare with a placeholder (for example `SHOW COLUMNS ... LIKE ?`) is retried once as text with driver-escaped values. That retry is refused for `??` placeholders, mismatched value counts, multibyte connection character sets and `NO_BACKSLASH_ESCAPES`.
- Binary values cannot be sent as parameters; binary results arrive as arrays of bytes.
- Cancelling a timed-out request on the database server is best effort. A timed-out write or COMMIT may have an unknown outcome.
- There is no query cache and no public prepared-statement API.
