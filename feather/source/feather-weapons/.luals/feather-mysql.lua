---@meta
-- Imported at runtime through @feather-mysql/lib/DB.lua. Parameters are scalar
-- varargs; exec returns an affected-row count, not a query result header.
---@class FeatherDatabase
---@field query fun(sql: string, ...: any): table[]
---@field one fun(sql: string, ...: any): table?
---@field value fun(sql: string, ...: any): any
---@field insert fun(sql: string, ...: any): number
---@field exec fun(sql: string, ...: any): number
---@field raw fun(sql: string, ...: any): table
---@field transaction fun(callback: fun(tx: FeatherDatabase): boolean): boolean
---@type FeatherDatabase
DB = {
    query = function(sql, ...) end,
    one = function(sql, ...) end,
    value = function(sql, ...) end,
    insert = function(sql, ...) end,
    exec = function(sql, ...) end,
    raw = function(sql, ...) end,
    transaction = function(callback) end,
}
