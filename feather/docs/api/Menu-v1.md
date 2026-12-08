---
description: "Legacy feather-menu v1 API for RedM: initiate(), RegisterMenu, pages, elements, events and notifications. Kept for existing standalone users."
---

# Menu v1 (legacy) <Badge type="info" text="Client" />

::: warning Legacy API
Feather resources now use [Menu v2](/api/Menu) (`feather-menu-v2`). This page documents the standalone `feather-menu` v1 resource (version 1.3.5) for servers and scripts that still depend on it. New code should use Menu v2.

Menu v2 is not a drop-in replacement. It has no `initiate()` export and no menu or page objects, so installing v2 alone does not make a v1 script work. Both resources can be installed side by side under their original folder names. Keep `feather-menu` running until every script that calls `exports['feather-menu']:initiate()` has been migrated, and check a resource's `fxmanifest.lua` dependencies to see which one it needs.
:::

`feather-menu` is a standalone NUI menu system. Menus are defined in client-side Lua through an object returned by `initiate()` and rendered by a Vue frontend. It has no framework dependency.

## Installation

1. Download `feather-menu.zip` from the [latest release](https://github.com/FeatherFramework/feather-menu/releases/latest). Do not use GitHub's source archive: it does not contain the built UI.
2. Extract the `feather-menu` folder into your server's `resources` directory.
3. Add it to `server.cfg` before the resources that use it:

```cfg
ensure feather-menu
```

On start the server checks that `ui/index.html` exists and prints an "INCORRECT DOWNLOAD" message if the built UI is missing.

## Initialize

Get the menu API object from the export. Everything else on this page is a method on that object or on the menus, pages and elements it returns.

```lua
local FeatherMenu = exports['feather-menu']:initiate()
```

## RegisterMenu

`FeatherMenu:RegisterMenu(menuID, config, callbacks)` registers a menu and returns a menu object. Registering the same `menuID` again replaces the earlier registration.

| Parameter | Type | Description |
| --- | --- | --- |
| `menuID` | string | Unique ID for the menu. Also used to store the dragged position. |
| `config` | table | Layout and behavior options (see below). |
| `callbacks` | table | Optional `opened`, `closed` and `topage` functions. |

**Config fields**

| Field | Type | Description |
| --- | --- | --- |
| `top` | string | Distance from the top of the screen. Default `'50%'`. |
| `left` | string | Distance from the left of the screen. Default `'50%'`. |
| `720width` | string | Menu width on screens 1280px wide and up. Default `'500px'`. |
| `1080width` | string | Menu width on screens 1920px wide and up. Default `'600px'`. |
| `2kwidth` | string | Menu width on screens 2560px wide and up. Default `'700px'`. |
| `4kwidth` | string | Menu width on screens 3840px wide and up. Default `'800px'`. |
| `height` | string | Fixed menu height. Default is sized to content. |
| `style` | table | CSS overrides for the menu window, as `['property'] = 'value'` pairs. |
| `headerslot.style` | table | CSS overrides for the header slot. |
| `contentslot.style` | table | CSS overrides for the content slot. Set a `height` here to make content scroll. |
| `footerslot.style` | table | CSS overrides for the footer slot. |
| `font` | table | Custom font: `url` (CSS import URL) or `nuiUrl` (font file path), plus `fontFamily`. |
| `draggable` | boolean | Allow dragging by the `header` element. Default `true`. A dragged position is remembered per `menuID`. |
| `canclose` | boolean | Show the close "X" and allow Escape to close. Default `true`. |
| `keyclicks` | table | Map of browser `KeyboardEvent.key` names to functions, called while the menu is open. |

**Callbacks**

| Callback | Receives |
| --- | --- |
| `opened(event)` | `{ action, menuid, config }` |
| `closed(event)` | `{ action, menuid }` |
| `topage(event)` | `{ action, menuid, pageid, elements }` |

```lua
local MyMenu = FeatherMenu:RegisterMenu('feather:character:menu', {
    top = '40%',
    left = '20%',
    ['720width'] = '500px',
    ['1080width'] = '600px',
    ['2kwidth'] = '700px',
    ['4kwidth'] = '900px',
    style = {
        -- ['border'] = '5px solid white',
        -- ['background-image'] = 'none',
        -- ['background-color'] = '#515A5A'
    },
    font = {
        -- Remote CSS import:
        -- url = 'https://fonts.googleapis.com/css2?family=Jaro:opsz@6..72&display=swap',
        -- fontFamily = 'Jaro',

        -- Font file served over NUI:
        -- nuiUrl = 'nui://my-resource/ui/fonts/myfont.ttf',
        -- fontFamily = 'myfont'
    },
    contentslot = {
        style = {
            ['height'] = '300px',
            ['min-height'] = '300px'
        }
    },
    draggable = true,
    -- canclose = false,
    keyclicks = {
        ['Backspace'] = function()
            print('Backspace pressed')
        end,
        ['Delete'] = function()
            print('Delete pressed')
        end
    }
}, {
    opened = function(event)
        print('Menu opened', event.menuid)
    end,
    closed = function(event)
        print('Menu closed', event.menuid)
    end,
    topage = function(event)
        print('Page changed', event.pageid)
    end
})
```

To remove a menu registration, call `MyMenu:UnRegister()`.

## RegisterPage

`menu:RegisterPage(pageID)` adds a page to a menu and returns a page object.

| Parameter | Type | Description |
| --- | --- | --- |
| `pageID` | string | Page ID, unique within the menu. |

```lua
local MyFirstPage = MyMenu:RegisterPage('first:page')
```

To remove a page, call `MyFirstPage:UnRegister()`.

## RegisterElement

`page:RegisterElement(type, data, callback)` adds an element to a page and returns an element object.

| Parameter | Type | Description |
| --- | --- | --- |
| `type` | string | Element type, such as `'button'` or `'slider'`. |
| `data` | table | Element fields. Each type is listed below. |
| `callback` | function | Optional. Called as `callback(data, element)` when the player interacts with the element. `data.value` holds the new value. |

Fields shared by most elements:

| Field | Type | Description |
| --- | --- | --- |
| `slot` | string | `'header'`, `'content'` (default) or `'footer'`. |
| `style` | table | CSS overrides for the element. Not applied to `line` or `bottomline`. |
| `id` | string | Custom element ID. Registering another element with the same ID on the page replaces it instead of adding a duplicate. Default is the type plus a counter. |
| `persist` | boolean | When `true` (default), the value from a callback is written back into the element so it survives page changes. |
| `sound` | table | `{ action = '...', soundset = '...' }` frontend sound played on interaction. Supported by `button`, `arrows`, `slider`, `toggle`, `checkbox`, `gridslider` and `pagearrows`. |

### header

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/b3d9f125-047a-4408-82b6-e6ca4f2ae5cb" alt="Menu v1 header element" width="587" height="139" loading="lazy" decoding="async">

The header is the drag handle. Without a header element a menu cannot be dragged.

| Field | Type | Description |
| --- | --- | --- |
| `value` | string | Text to display. |
| `draggable` | boolean | Set `false` to stop this header acting as a drag handle. |

```lua
MyFirstPage:RegisterElement('header', {
    value = 'My First Menu',
    slot = 'header',
    style = {}
})
```

### subheader

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/a04bc28a-2742-4576-ade6-41e8aa5a8049" alt="Menu v1 subheader element" width="494" height="45" loading="lazy" decoding="async">

| Field | Type | Description |
| --- | --- | --- |
| `value` | string | Text to display. |

```lua
MyFirstPage:RegisterElement('subheader', {
    value = 'First Page',
    slot = 'header'
})
```

### line and bottomline

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/8a5f0815-f920-4a84-bbc4-87181f1cba4c" alt="Menu v1 line element" width="553" height="39" loading="lazy" decoding="async">

Horizontal separators. They accept `slot` and `id` only.

```lua
MyFirstPage:RegisterElement('line', { slot = 'header' })
MyFirstPage:RegisterElement('bottomline')
```

### textdisplay

Read-only text.

| Field | Type | Description |
| --- | --- | --- |
| `value` | string | Text to display. |

```lua
local TextDisplay = MyFirstPage:RegisterElement('textdisplay', {
    value = 'Some text',
    style = {}
})
```

### input

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/22c2c9de-e6a5-44ca-ac96-882ca4a7992c" alt="Menu v1 input element" width="580" height="112" loading="lazy" decoding="async">

Single-line text input. The callback fires about 500ms after the player stops typing.

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Label text. |
| `placeholder` | string | Text shown while the input is empty. |

```lua
local inputValue = ''
MyFirstPage:RegisterElement('input', {
    label = 'My First Input',
    placeholder = 'Type something!'
}, function(data)
    inputValue = data.value
end)
```

### textarea

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/d7026749-50dd-4b2e-882e-b10a820e65ad" alt="Menu v1 textarea element" width="548" height="186" loading="lazy" decoding="async">

Multi-line text input.

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Label text. |
| `placeholder` | string | Text shown while empty. |
| `rows` | string or number | Visible rows. |
| `cols` | string or number | Visible columns. Omit for full width. |
| `resize` | boolean | Whether the player can resize the box. |

```lua
MyFirstPage:RegisterElement('textarea', {
    label = 'Biography',
    placeholder = 'Type something!',
    rows = '4',
    resize = false
}, function(data)
    print('Textarea value:', data.value)
end)
```

### button

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/a361d4d2-21f3-43e9-b557-7963ee59db5f" alt="Menu v1 button element" width="537" height="76" loading="lazy" decoding="async">

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Button text. |
| `html` | string | Optional HTML rendered inside the button instead of `label`. |

```lua
MyFirstPage:RegisterElement('button', {
    label = 'Update',
    -- sound = { action = 'SELECT', soundset = 'RDRO_Character_Creator_Sounds' },
}, function()
    print('Button clicked')
end)
```

### arrows

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/25f43ecf-80dd-4afe-8d41-81941c35cc02" alt="Menu v1 arrows element" width="538" height="71" loading="lazy" decoding="async">

Left/right selector over a list of options.

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Label text. |
| `start` | number | 1-based index of the option shown first. |
| `options` | table | Array of strings, or tables with a `display` field plus any extra data. |

The callback's `data.value` is the selected option (the string or table you supplied).

```lua
MyFirstPage:RegisterElement('arrows', {
    label = 'Hair Color',
    start = 2,
    options = {
        { display = 'Black', extra = 'data' },
        'Brown',
        'Blonde',
        'Red'
    }
}, function(data)
    print('Selected:', type(data.value) == 'table' and data.value.display or data.value)
end)
```

### dropdown

A click-to-open list.

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Label text. |
| `options` | table | Array of `{ text = '...', value = ... }` entries. |
| `placeholder` | string | Text shown before a selection. Default `'Select an option'`. |
| `selectedValue` | string or number | The `value` of the option to show as selected. Updating it with `element:update` changes the displayed selection. |

The callback's `data.value` is the selected option's `value`.

```lua
MyFirstPage:RegisterElement('dropdown', {
    label = 'Select a color',
    options = {
        { text = 'Black', value = 'black' },
        { text = 'Brown', value = 'brown' },
        { text = 'Blonde', value = 'blonde' }
    },
    selectedValue = 'brown'
}, function(data)
    print('Selected:', data.value)
end)
```

### slider

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/9f29001b-9a2e-44ec-bc69-fad28158a193" alt="Menu v1 slider element" width="535" height="66" loading="lazy" decoding="async">

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Label text. |
| `start` | number | Starting value. |
| `min` | number | Minimum value. |
| `max` | number | Maximum value. |
| `steps` | number | Increment per tick. |

```lua
MyFirstPage:RegisterElement('slider', {
    label = 'Eye Color',
    start = 1,
    min = 0,
    max = 100,
    steps = 1
}, function(data)
    print('Slider:', data.value)
end)
```

### toggle and checkbox

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/9ea6e0c2-ec8c-4ed5-8a18-6085763b2523" alt="Menu v1 toggle element" width="536" height="60" loading="lazy" decoding="async">

Both take the same fields and pass a boolean in `data.value`.

| Field | Type | Description |
| --- | --- | --- |
| `label` | string | Label text. |
| `start` | boolean | Starting state. |

```lua
MyFirstPage:RegisterElement('toggle', {
    label = 'Glasses',
    start = true
}, function(data)
    print('Glasses:', data.value)
end)

MyFirstPage:RegisterElement('checkbox', {
    label = 'Remember me',
    start = false
}, function(data)
    print('Checked:', data.value)
end)
```

### gridslider

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/5dd4713c-8d9d-4a1d-a198-027c6d0c45bc" alt="Menu v1 grid slider element" width="473" height="307" loading="lazy" decoding="async">

Two-axis selector. The callback's `data.value` is `{ x = ..., y = ... }`.

| Field | Type | Description |
| --- | --- | --- |
| `leftlabel` | string | Text on the left edge. |
| `rightlabel` | string | Text on the right edge. |
| `toplabel` | string | Text on the top edge. |
| `bottomlabel` | string | Text on the bottom edge. |
| `maxx` | number | Maximum x value. |
| `maxy` | number | Maximum y value. |
| `arrowsteps` | number | Distance moved per arrow-key press. |
| `precision` | number | Decimal places in the output. |

```lua
MyFirstPage:RegisterElement('gridslider', {
    leftlabel = 'thin',
    rightlabel = 'heavy',
    toplabel = 'tall',
    bottomlabel = 'short',
    maxx = 1,
    maxy = 1,
    arrowsteps = 10,
    precision = 1
}, function(data)
    print('X:', data.value.x, 'Y:', data.value.y)
end)
```

### imageboxcontainer

A grid of clickable image boxes. Each item in `items` is a table with a `data` table holding `img`, `label`, `tooltip`, `disabled`, `sound` and `style`.

The callback receives `data.action == 'child-click'` and the clicked item in `data.child`.

```lua
MyFirstPage:RegisterElement('imageboxcontainer', {
    items = {
        { data = { img = 'nui://my-resource/images/hat.png', label = 'Hat', tooltip = 'A hat' } },
        { data = { img = 'nui://my-resource/images/boots.png', label = 'Boots', disabled = true } }
    }
}, function(data)
    if data.action == 'child-click' then
        print('Clicked:', data.child.data.label)
    end
end)
```

### html

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/ff2f5be7-909d-4c9e-abda-fde2d2cb3d2f" alt="Menu v1 custom HTML element" width="473" height="135" loading="lazy" decoding="async">

Renders raw HTML. Only pass markup you control.

| Field | Type | Description |
| --- | --- | --- |
| `value` | string | HTML to render. |

```lua
MyFirstPage:RegisterElement('html', {
    value = [[
        <div style="color: red; text-align: center;">Hello!</div>
    ]]
})
```

### pagearrows

<img src="https://github.com/FeatherFramework/feather-website/assets/10902965/541c7387-2517-4ecf-a8b3-d4d8314f9046" alt="Menu v1 page arrows element" width="500" height="53" loading="lazy" decoding="async">

Back/forward buttons with a counter. The callback's `data.value` is `'back'` or `'forward'`. The element does not change pages on its own.

| Field | Type | Description |
| --- | --- | --- |
| `total` | number | Total shown in the counter (`x/total`). |
| `current` | number | Current number shown in the counter (`current/x`). |

```lua
MyFirstPage:RegisterElement('pagearrows', {
    slot = 'footer',
    total = 3,
    current = 1
}, function(data)
    if data.value == 'forward' then
        MySecondPage:RouteTo()
    end
end)
```

## Open and close

`menu:Open(options)` opens a menu and gives it NUI focus.

| Option | Type | Description |
| --- | --- | --- |
| `startupPage` | page object | Page to show when the menu opens. |
| `cursorFocus` | boolean | NUI cursor focus. Default `true`. |
| `menuFocus` | boolean | NUI keyboard focus. Default `true`. |
| `overrideMenu` | boolean | Default `true`: close any other open menu first. `false` refuses to open while another menu is open. |
| `sound` | table | `{ action, soundset }` played on open. |

```lua
MyMenu:Open({
    startupPage = MyFirstPage,
    -- cursorFocus = false,
    -- menuFocus = false,
    -- sound = { action = 'SELECT', soundset = 'RDRO_Character_Creator_Sounds' }
})
```

`menu:Close(options)` closes the menu and releases NUI focus. It accepts an optional `sound` table.

```lua
MyMenu:Close()
```

When the game pause menu opens, the active menu closes and reopens on the same page after the pause menu closes.

## Change pages

`page:RouteTo()` shows a page. The menu must already be open.

```lua
MySecondPage:RouteTo()
```

## Update and remove elements

`element:update(data)` merges new fields into an element. If the element's page is visible, the change is sent to the UI immediately.

```lua
TextDisplay:update({
    value = 'Hello World!'
})

-- Override a control's value, for example a slider
MySlider:update({ value = 1 })
```

`element:UnRegister()` removes an element and its callback. The visible page reflects the removal the next time the page is shown.

```lua
TextDisplay:UnRegister()
```

## Events

v1 also fires local client events, which any client script can listen for.

| Event | Payload |
| --- | --- |
| `FeatherMenu:opened` | `{ action, menuid, config }` |
| `FeatherMenu:closed` | `{ action, menuid }` |
| `FeatherMenu:Page:RoutedTo` | `{ action, menuid, pageid, elements }` |

```lua
AddEventHandler('FeatherMenu:opened', function(menudata)
    print('Menu opened', menudata.menuid)
end)

AddEventHandler('FeatherMenu:closed', function(menudata)
    print('Menu closed', menudata.menuid)
end)

AddEventHandler('FeatherMenu:Page:RoutedTo', function(menudata)
    print('Page shown', menudata.menuid, menudata.pageid)
end)
```

## Notifications

`FeatherMenu:Notify(config, callback)` shows a toast notification. In the current framework, notifications belong to `feather-notify`; this function exists only in v1.

| Field | Type | Description |
| --- | --- | --- |
| `message` | string | Notification text. |
| `type` | string | `info`, `success`, `warning`, `error` or `default`. |
| `autoClose` | number | Milliseconds before closing. Default `3000`. |
| `position` | string | `top-left`, `top-center`, `top-right` (default), `bottom-left`, `bottom-center` or `bottom-right`. |
| `transition` | string | `bounce`, `flip`, `slide` or `zoom` (default). |
| `hideProgressBar` | boolean | Hide the progress bar. |
| `rtl` | boolean | Right-to-left layout. |
| `style` | table | CSS overrides for the container. |
| `toastStyle` | table | CSS overrides for the toast. |
| `progressStyle` | table | CSS overrides for the progress bar. |
| `icon` | string or boolean | An emoji or other icon text, or `true` for the default icons. |

The optional callback runs when the notification opens and when it closes, with `data.type` set to `'opened'` or `'closed'` and `data.id` set to the notification ID.

```lua
FeatherMenu:Notify({ message = 'Saved', type = 'success' }, function(data)
    print(data.type .. ' : ' .. data.id)
end)
```

## Full example

![Menu v1 example, first page](https://github.com/FeatherFramework/feather-menu/assets/10902965/a6b73f8e-a851-4478-b332-5b20559ac9a5)

```lua
local FeatherMenu = exports['feather-menu']:initiate()

RegisterCommand('TestMenu', function()
    local MyMenu = FeatherMenu:RegisterMenu('feather:test:menu', {
        top = '40%',
        left = '20%',
        contentslot = {
            style = { ['height'] = '300px', ['min-height'] = '300px' }
        },
        draggable = true
    })

    local FirstPage = MyMenu:RegisterPage('first:page')
    local SecondPage = MyMenu:RegisterPage('second:page')

    ---- First page ----
    FirstPage:RegisterElement('header', { value = 'My First Menu', slot = 'header' })
    FirstPage:RegisterElement('subheader', { value = 'First Page', slot = 'header' })
    FirstPage:RegisterElement('line', { slot = 'header' })

    local TextDisplay = FirstPage:RegisterElement('textdisplay', { value = 'Type below, then press Update' })

    local inputValue = ''
    FirstPage:RegisterElement('input', {
        label = 'My First Input',
        placeholder = 'Type something!'
    }, function(data)
        inputValue = data.value
    end)

    FirstPage:RegisterElement('button', { label = 'Update' }, function()
        TextDisplay:update({ value = inputValue })
    end)

    FirstPage:RegisterElement('slider', {
        label = 'Eye Color', start = 1, min = 0, max = 100, steps = 1
    }, function(data)
        print('Slider:', data.value)
    end)

    FirstPage:RegisterElement('toggle', { label = 'Glasses', start = true }, function(data)
        print('Glasses:', data.value)
    end)

    FirstPage:RegisterElement('line', { slot = 'footer' })
    FirstPage:RegisterElement('pagearrows', { slot = 'footer', total = 2, current = 1 }, function(data)
        if data.value == 'forward' then SecondPage:RouteTo() end
    end)

    ---- Second page ----
    SecondPage:RegisterElement('header', { value = 'My First Menu', slot = 'header' })
    SecondPage:RegisterElement('subheader', { value = 'Second Page', slot = 'header' })
    SecondPage:RegisterElement('line', { slot = 'header' })
    SecondPage:RegisterElement('button', { label = 'Close' }, function()
        MyMenu:Close()
    end)
    SecondPage:RegisterElement('line', { slot = 'footer' })
    SecondPage:RegisterElement('pagearrows', { slot = 'footer', total = 2, current = 2 }, function(data)
        if data.value == 'back' then FirstPage:RouteTo() end
    end)

    MyMenu:Open({ startupPage = FirstPage })
end)
```
