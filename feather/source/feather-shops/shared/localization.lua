local english=ShopEnglishTranslations
local registered={}
for key,value in pairs(english) do registered['ui_shops_'..key]=value end
exports['feather-core']:RegisterLocale('en_us',registered)
function ShopText(source,key,...)
    local fallback=english[key] or english.error_generic
    local args=table.pack(...)
    local called,result=pcall(function() return exports['feather-core']:TranslateLocale(source,'ui_shops_'..key,table.unpack(args,1,args.n)) end)
    if called and type(result)=='table' and result.ok and type(result.value)=='string'
        and not result.value:match('^Translation %[') and not result.value:match('^Locale %[') then return result.value end
    return string.format(fallback,...)
end

-- Catalog labels can be translated by item/store key. The provider's English
-- label is the fallback; selection remains feather-settings' Core account locale.
function ShopCatalogText(source,key,fallback)
    local called,result=pcall(function() return exports['feather-core']:TranslateLocale(source,key) end)
    if called and type(result)=='table' and result.ok and type(result.value)=='string'
        and not result.value:match('^Translation %[') and not result.value:match('^Locale %[') then return result.value end
    return fallback
end
