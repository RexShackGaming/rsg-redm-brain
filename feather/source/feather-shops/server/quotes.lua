local Ok, Err, Copy = ShopService.Ok, ShopService.Err, ShopService.Copy
local quotes = {}
local function IsCallable(value)
    return type(value) == 'function' or (type(value) == 'table'
        and type(rawget(value, '__cfx_functionReference')) == 'string')
end

-- Revision describes all material quote/catalog fields in a fixed order.
local function Revision(shop, offer)
    local material = table.concat({ shop.id, tostring(shop.organizationId), tostring(shop.position.x),
        tostring(shop.position.y), tostring(shop.position.z), offer.id,
        offer.itemName, offer.currency, tostring(offer.unitPrice),
        tostring(offer.maximumQuantity),tostring(offer.packSize or 1) }, '|')
    local hash = 2166136261
    for index = 1, #material do hash = ((hash ~ material:byte(index)) * 16777619) & 0xffffffff end
    return ('catalog:%08x'):format(hash)
end
local function Terms(request)
    if type(request) ~= 'table' or not ShopService.Uuid(request.shopId)
        or not ShopService.Uuid(request.offerId)
        or not ShopService.Integer(request.quantity, 1, 100) then
        return Err('invalid_input', 'Shop, offer, and whole-number quantity are required.')
    end
    for key in pairs(request) do
        if key ~= 'shopId' and key ~= 'offerId' and key ~= 'quantity' then
            return Err('invalid_input', 'Quote requests may not supply prices or buyer identity.')
        end
    end
    local found = ShopService.GetCatalog(request.shopId)
    if not found.ok then return found end
    local shop, offer = found.value
    for _, candidate in ipairs(shop.offers) do
        if candidate.id == request.offerId then offer = candidate; break end
    end
    if not offer then return Err('offer_not_found', 'Offer does not belong to this shop.') end
    if request.quantity > offer.maximumQuantity then
        return Err('invalid_quantity', 'Offer quantity limit exceeded.')
    end
    if not ShopService.Integer(offer.packSize or 1,1,100)
        or request.quantity*(offer.packSize or 1)>100 then
        return Err('invalid_quantity','Purchase exceeds the package delivery limit.')
    end
    return Ok({ shop = shop, offer = offer, quantity = request.quantity,
        total = offer.unitPrice * request.quantity, revision = Revision(shop, offer) })
end

local function Definition(itemName)
    local called,listed=pcall(function() return exports['feather-inventory']:GetShopCheckoutDefinition(itemName) end)
    if not called or type(listed)~='table' or not listed.ok then
        return Err('item_unavailable','Active Inventory checkout definition required.')
    end
    local definition=listed.value
    local weapon=definition.type=='item_weapon' or definition.type=='weapon'
    if weapon then
        local accepted,result=pcall(function() return exports['feather-weapons']:GetShopWeaponDefinition(itemName) end)
        if not accepted or type(result)~='table' or not result.ok or definition.instanceMode~='unique' then
            return Err('item_unavailable','An admitted canonical firearm is required.')
        end
    elseif definition.instanceMode~='stack' then return Err('item_unavailable','Ordinary checkout requires a stack item.') end
    return Ok({id=definition.id,name=definition.name,weapon=weapon})
end
local function Near(source, shop)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 or not DoesEntityExist(ped) then
        return Err('player_unavailable', 'Player ped is unavailable.')
    end
    local position = GetEntityCoords(ped)
    local dx, dy, dz = position.x - shop.position.x,
        position.y - shop.position.y, position.z - shop.position.z
    if dx * dx + dy * dy + dz * dz > Config.Quotes.maximumDistance ^ 2 then
        return Err('out_of_range', 'Move closer to the shop.')
    end
    return Ok(true)
end
local function BindingCurrent(source, quote)
    return exports['feather-core']:IsSessionCurrent(source, quote.sessionId, quote.characterId) == true
end

local function BasketTerms(request)
    if type(request)~='table' or not ShopService.Uuid(request.shopId) or type(request.lines)~='table'
        or #request.lines<1 or #request.lines>20 then return Err('invalid_input','Choose 1 to 20 basket lines.') end
    for key in pairs(request) do if key~='shopId' and key~='lines' then return Err('invalid_input','Unexpected basket field.') end end
    local seen,lines,total,count,currency={}, {},0,0,nil
    local entries=0
    for key in pairs(request.lines) do
        if not ShopService.Integer(key,1,#request.lines) then return Err('invalid_input','Dense basket lines required.') end
        entries=entries+1
    end
    if entries~=#request.lines then return Err('invalid_input','Dense basket lines required.') end
    for index,line in ipairs(request.lines) do
        if type(line)~='table' then return Err('invalid_input','Basket line required.',{line=index}) end
        for key in pairs(line) do if key~='offerId' and key~='quantity' then return Err('invalid_input','Unexpected line field.',{line=index}) end end
        if seen[line.offerId] then return Err('invalid_input','Duplicate basket offer.',{line=index}) end
        local terms=Terms({shopId=request.shopId,offerId=line.offerId,quantity=line.quantity})
        if not terms.ok then terms.details={line=index};return terms end
        local offer=terms.value.offer
        if currency and currency~=offer.currency then return Err('mixed_currency','Choose one currency per basket.',{line=index}) end
        currency=offer.currency;seen[line.offerId]=true
        count=count+line.quantity*(offer.packSize or 1);total=total+terms.value.total
        if count>100 or not ShopService.Integer(total,1,1000000000000) then
            return Err('invalid_quantity','Basket exceeds the delivery limit.',{line=index}) end
        lines[index]={offerId=offer.id,itemName=offer.itemName,quantity=line.quantity,
            packSize=offer.packSize or 1,itemQuantity=line.quantity*(offer.packSize or 1),
            unitPrice=offer.unitPrice,total=terms.value.total,catalogRevision=terms.value.revision}
    end
    return Ok({lines=lines,total=total,itemQuantity=count,currency=currency})
end
local function BasketCurrent(quote)
    local requested={shopId=quote.shopId,lines={}}
    for i,line in ipairs(quote.lines) do requested.lines[i]={offerId=line.offerId,quantity=line.quantity} end
    local terms=BasketTerms(requested)
    if not terms.ok then return false,terms.details and terms.details.line end
    for i,line in ipairs(terms.value.lines) do
        if line.catalogRevision~=quote.lines[i].catalogRevision then return false,i end
    end
    if terms.value.total~=quote.total then return false end
    local shop=ShopService.GetCatalog(quote.shopId)
    return shop.ok and Near(quote.source,shop.value).ok
end

local function CreateBasket(request,source)
    if not ShopService.IsReady() or not ShopService.Integer(source,1,2147483647) then return Err('not_ready','Shop unavailable.') end
    local supported=exports['feather-inventory']:GetShopCheckoutContract()
    if type(supported)~='table' or supported.ready~=true or supported.basketDelivery~=1 then return Err('dependency_unavailable','Basket checkout unavailable.') end
    local terms=BasketTerms(request);if not terms.ok then return terms end
    local session=exports['feather-core']:GetSessionContext(source)
    if not session or not session.ok then return Err('session_expired','Current buyer required.') end
    for index,line in ipairs(terms.value.lines) do
        local definition=Definition(line.itemName)
        if not definition.ok then definition.details={line=index};return definition end
        if definition.value.weapon and line.itemQuantity~=1 then return Err('invalid_quantity','Choose one of each weapon.',{line=index}) end
        line.definitionId=definition.value.id
    end
    local currency=exports['feather-economy']:GetCurrency(terms.value.currency)
    if not currency or not currency.ok or not currency.value.enabled then return Err('currency_unavailable','Currency unavailable.') end
    local quote=terms.value
    quote.id=DB.value('SELECT UUID()');quote.source=source;quote.shopId=request.shopId
    quote.accountId=session.value.accountId;quote.characterId=session.value.characterId;quote.sessionId=session.value.sessionId
    quote.expiresAt=os.time()+Config.Quotes.lifetimeSeconds;quote.currencyPrecision=currency.value.precision
    -- Header represents one complete basket, not a unit of its first item.
    local first=quote.lines[1]
    quote.offerId=first.offerId;quote.itemName=first.itemName;quote.definitionId=first.definitionId
    quote.quantity=1;quote.packSize=1;quote.unitPrice=quote.total;quote.catalogRevision='basket-v1'
    local commerce=ShopOrganizations.CheckCommerce(quote.shopId)
    if not commerce.ok then return commerce end
    if not ShopService.Uuid(quote.id) or not BindingCurrent(source,quote) or not BasketCurrent(quote) then
        return Err('quote_expired','Basket or buyer changed.') end
    quotes[source]=quote
    return Ok(Copy(quote))
end

local function CreateQuote(request, source)
    if not ShopService.IsReady() then return Err('not_ready', 'Shops is not ready.') end
    if not ShopService.Integer(source, 1, 2147483647) then return Err('invalid_input', 'Active player source required.') end
    local terms = Terms(request)
    if not terms.ok then return terms end
    local commerce=ShopOrganizations.CheckCommerce(request.shopId)
    if not commerce.ok then return commerce end
    local session = exports['feather-core']:GetSessionContext(source)
    if type(session) ~= 'table' or not session.ok then
        return Err('session_expired', 'Active character session required.')
    end
    local definition = Definition(terms.value.offer.itemName)
    if not definition.ok then return definition end
    if definition.value.weapon and (request.quantity~=1 or (terms.value.offer.packSize or 1)~=1) then
        return Err('invalid_quantity','Purchase one canonical weapon at a time.') end
    local currency = exports['feather-economy']:GetCurrency(terms.value.offer.currency)
    if type(currency) ~= 'table' or not currency.ok or not currency.value.enabled then
        return Err('currency_unavailable', 'Offer currency is unavailable.')
    end
    local quote = { id = DB.value('SELECT UUID()'), source = source,
        sessionId = session.value.sessionId, characterId = session.value.characterId,
        accountId = session.value.accountId, shopId = request.shopId, offerId = request.offerId,
        itemName = terms.value.offer.itemName, definitionId = definition.value.id,
        quantity = request.quantity, packSize=terms.value.offer.packSize or 1,
        itemQuantity=request.quantity*(terms.value.offer.packSize or 1), currency = terms.value.offer.currency,
        unitPrice = terms.value.offer.unitPrice, total = terms.value.total, currencyPrecision=currency.value.precision,
        catalogRevision = terms.value.revision, expiresAt = os.time() + Config.Quotes.lifetimeSeconds }
    -- Definition and UUID lookups may yield: re-check identity and position last.
    if not BindingCurrent(source, quote) then return Err('session_expired', 'Buyer session changed.') end
    local nearby = Near(source, terms.value.shop)
    if not nearby.ok then return nearby end
    if not ShopService.Uuid(quote.id) then return Err('internal_error', 'Could not allocate quote identity.') end
    commerce=ShopOrganizations.CheckCommerce(request.shopId)
    if not commerce.ok then return commerce end
    if not BindingCurrent(source,quote) then return Err('session_expired','Buyer session changed.') end
    quotes[source] = quote -- one outstanding quote per source; replaces previous quote
    return Ok(Copy(quote))
end
local function ValidateQuote(quoteId, source)
    if not ShopService.IsReady() then return Err('not_ready', 'Shops is not ready.') end
    if not ShopService.Uuid(quoteId) or not ShopService.Integer(source, 1, 2147483647) then
        return Err('invalid_input', 'Quote UUID and active player source required.')
    end
    local quote = quotes[source]
    if not quote or quote.id ~= quoteId then return Err('quote_not_found', 'Quote is not current for this buyer.') end
    if quote.expiresAt <= os.time() then quotes[source] = nil; return Err('quote_expired', 'Quote expired.') end
    if not BindingCurrent(source, quote) then quotes[source] = nil; return Err('session_expired', 'Buyer session changed.') end
    if quote.lines then
        local current,line=BasketCurrent(quote)
        if not current then return Err('catalog_changed','Basket changed. Review it again.',{line=line}) end
        local currency=exports['feather-economy']:GetCurrency(quote.currency)
        if not currency or not currency.ok or not currency.value.enabled then return Err('currency_unavailable','Currency unavailable.') end
        for index,line in ipairs(quote.lines) do
            local definition=Definition(line.itemName)
            if not definition.ok or definition.value.id~=line.definitionId then return Err('item_unavailable','Basket item unavailable.',{line=index}) end
        end
        local commerce=ShopOrganizations.CheckCommerce(quote.shopId)
        if not commerce.ok then return commerce end
        if quotes[source]~=quote or not BindingCurrent(source,quote) or quote.expiresAt<=os.time() or not BasketCurrent(quote) then
            return Err('quote_expired','Basket or buyer changed.') end
        return Ok(Copy(quote))
    end
    local terms = Terms({ shopId = quote.shopId, offerId = quote.offerId, quantity = quote.quantity })
    if not terms.ok or terms.value.revision ~= quote.catalogRevision then
        quotes[source] = nil
        return Err('catalog_changed', 'Quoted offer has changed.')
    end
    local definition = Definition(quote.itemName)
    if not definition.ok then return definition end
    if definition.value.id ~= quote.definitionId then return Err('catalog_changed', 'Item definition changed.') end
    local currency = exports['feather-economy']:GetCurrency(quote.currency)
    if type(currency) ~= 'table' or not currency.ok or not currency.value.enabled then
        return Err('currency_unavailable', 'Quoted currency is unavailable.')
    end
    if not BindingCurrent(source, quote) then return Err('session_expired', 'Buyer session changed.') end
    if quotes[source] ~= quote then return Err('quote_not_found', 'Quote was replaced while validating.') end
    local nearby = Near(source, terms.value.shop)
    if not nearby.ok then return nearby end
    if quote.expiresAt <= os.time() then return Err('quote_expired', 'Quote expired.') end
    local commerce=ShopOrganizations.CheckCommerce(quote.shopId)
    if not commerce.ok then return commerce end
    if not BindingCurrent(source,quote) then return Err('session_expired','Buyer session changed.') end
    if quotes[source]~=quote then return Err('quote_not_found','Quote was replaced while validating.') end
    return Ok(Copy(quote))
end
-- Non-yielding authority checks used while Inventory holds the checkout
-- transaction. Catalog/session/position are memory/native reads; no DB work.
local function CurrentQuote(quoteId,source,expected)
    local quote=quotes[source]
    if not quote or quote.id~=quoteId or type(expected)~='table' then return false end
    for _,key in ipairs({'id','sessionId','characterId','accountId','shopId','offerId',
        'itemName','definitionId','quantity','packSize','itemQuantity','currency','unitPrice','total','catalogRevision','expiresAt'}) do
        if quote[key]~=expected[key] then return false end
    end
    if quote.expiresAt<=os.time() or not BindingCurrent(source,quote) then return false end
    if quote.lines then
        if type(expected.lines)~='table' or #expected.lines~=#quote.lines then return false end
        for i,line in ipairs(quote.lines) do
            for _,key in ipairs({'offerId','itemName','definitionId','quantity','packSize','itemQuantity','unitPrice','total','catalogRevision'}) do
                if line[key]~=expected.lines[i][key] then return false end
            end
        end
        return BasketCurrent(quote)
    end
    local terms=Terms({shopId=quote.shopId,offerId=quote.offerId,quantity=quote.quantity})
    return terms.ok and terms.value.revision==quote.catalogRevision and Near(source,terms.value.shop).ok or false
end
local function Allowed()
    return Config.Quotes.trustedCallers[GetInvokingResource() or ''] == true
end
ShopQuotes = { Create = CreateQuote, CreateBasket=CreateBasket, Validate = ValidateQuote, Current = CurrentQuote,
    Capture = function(id,source)
        local quote=quotes[source]
        if not quote or not CurrentQuote(id,source,quote) then return Err('quote_expired','Quote or buyer authority changed.') end
        return Ok(Copy(quote))
    end }
exports('CreateQuote', function(request, source)
    if not Allowed() then return Err('authorization_denied', 'Quote caller is not trusted.') end
    return CreateQuote(request, source)
end)
exports('ValidateQuote', function(quoteId, source)
    if not Allowed() then return Err('authorization_denied', 'Quote caller is not trusted.') end
    return ValidateQuote(quoteId, source)
end)
AddEventHandler('playerDropped', function() quotes[source] = nil end)
CreateThread(function()
    while true do
        Wait(30000)
        for source, quote in pairs(quotes) do
            if quote.expiresAt <= os.time() then quotes[source] = nil end
        end
    end
end)

ShopService.RegisterDevCommand('ShopQuoteContractSmokeTest', function(source)
    if source ~= 0 then return end
    if not ShopService.IsReady() then print('[ShopQuoteContractSmokeTest] FAIL service not ready'); return end
    local shop = Config.Shops[1]
    local offer = shop and shop.offers[1]
    if not offer then print('[ShopQuoteContractSmokeTest] FAIL test offer required'); return end
    local base = { shopId = shop.id, offerId = offer.id, quantity = 2 }
    local valid = Terms(base)
    local tests = { { 'authoritative total', valid.ok and valid.value.total == offer.unitPrice * 2 },
        { 'inventory definition valid', Definition(offer.itemName).ok } }
    for _, quantity in ipairs({ 0, -1, 1.5, '2', offer.maximumQuantity + 1 }) do
        local request = Copy(base); request.quantity = quantity
        local rejected = Terms(request)
        tests[#tests + 1] = { 'quantity rejected ' .. tostring(quantity), not rejected.ok }
    end
    local tampered = Copy(base); tampered.total = 1; tampered.unitPrice = 1
    local rejected = Terms(tampered)
    tests[#tests + 1] = { 'price tampering rejected', not rejected.ok and rejected.code == 'invalid_input' }
    local unknown = Copy(base); unknown.offerId = 'ffffffff-ffff-4fff-8fff-ffffffffffff'
    rejected = Terms(unknown)
    tests[#tests + 1] = { 'unknown offer rejected', not rejected.ok and rejected.code == 'offer_not_found' }
    local changed = Copy(offer); changed.unitPrice = changed.unitPrice + 1
    tests[#tests + 1] = { 'revision binds price', Revision(shop, offer) ~= Revision(shop, changed) }
    tests[#tests + 1] = { 'stale session rejected', not BindingCurrent(65535,
        { sessionId = 'invalid', characterId = 'invalid' }) }
    local passed = 0
    for _, test in ipairs(tests) do
        if test[2] then passed = passed + 1 end
        print(('[ShopQuoteContractSmokeTest] %-28s %s'):format(test[1], test[2] and 'PASS' or 'FAIL'))
    end
    print(('[ShopQuoteContractSmokeTest] done %d/%d passed (no funds moved)'):format(passed, #tests))
end, true)
ShopService.RegisterDevCommand('ShopQuoteLiveTest', function(source, args)
    if source ~= 0 then return end
    local target = tonumber(args[1])
    local shop = Config.Shops[1]
    if not target or not shop or not shop.offers[1] then
        print('[ShopQuoteLiveTest] usage: ShopQuoteLiveTest <active source near test shop>'); return
    end
    local created = CreateQuote({ shopId = shop.id, offerId = shop.offers[1].id, quantity = 2 }, target)
    if not created.ok then
        print(('[ShopQuoteLiveTest] FAIL code=%s message=%s'):format(created.code, created.message)); return
    end
    local validated = ValidateQuote(created.value.id, target)
    created.value.total = 1
    local isolated = ValidateQuote(created.value.id, target)
    local passed = validated.ok and isolated.ok and isolated.value.total == shop.offers[1].unitPrice * 2
    print(('[ShopQuoteLiveTest] %s quantity=2 total=%s sessionBound=true snapshotIsolated=%s (no funds moved)'):format(
        passed and 'PASS' or 'FAIL', tostring(validated.ok and validated.value.total), tostring(passed)))
end, true)
