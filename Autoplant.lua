-- New Lua Script-- ===== CONFIG =====
plant_worlds = {
    {'QEODV|medeihak278', 5667},
    {'JCDQC|medeihak278', 5667},
    {'HNDQO|medeihak278', 5667},
    {'MZMFJ|medeihak278', 5667},
    {'GPRCV|medeihak278', 5667},
}
seed_storages = {'spsed63|medeihak278'}
-- ==================

_G.running = false
_G.busy    = false

function splitWorld(str)
    local w, d = str:match("(.+)|(.+)")
    return w, d
end

function waitWorld(name, timeout)
    local t = 0
    while t < timeout do
        if string.lower(GetWorldName()) == string.lower(name) then return true end
        sleep(200)
        t = t + 200
    end
    return false
end

function waitPos(x, y, timeout)
    local t = 0
    while t < timeout do
        if getLocal().posX // 32 == x and getLocal().posY // 32 == y then return true end
        sleep(100)
        t = t + 100
    end
    return false
end

function gotoWorld(worldStr)
    local w, d = splitWorld(worldStr)
    if string.lower(GetWorldName()) == string.lower(w) then return true end
    growtopia.notify("Warping to "..w)
    sendPacket(3, "action|join_request\nname|"..w.."|"..d.."\ninvitedWorld|0")
    sleep(3000)
    if not waitWorld(w, 10000) then
        growtopia.notify("Failed warp to "..w)
        return false
    end
    sleep(1500)
    return true
end

function inv(itemid)
    for _, v in pairs(getInventory()) do
        if v.id == itemid then return v.amount end
    end
    return 0
end

function safeFindPath(x, y)
    pcall(FindPath, x, y)
end

function takeSeedFromStorage(seedID)
    for _, storage in ipairs(seed_storages) do
        if not gotoWorld(storage) then return false end
        sleep(1500)
        local objs = getObjectList()
        for _, obj in ipairs(objs) do
            if obj.itemid == seedID then
                local ox = obj.pos.x // 32
                local oy = obj.pos.y // 32
                safeFindPath(ox, oy)
                waitPos(ox, oy, 3000)
                sleep(300)
                local prev = inv(seedID)
                local t = 0
                while inv(seedID) <= prev and t < 3000 do
                    sleep(100)
                    t = t + 100
                end
                growtopia.notify("Took seed "..seedID.." ("..inv(seedID)..")")
                return true
            end
        end
    end
    growtopia.notify("No seed found in storage!")
    return false
end

function plantWorld(worldStr, seedID)
    if not gotoWorld(worldStr) then return false end
    sleep(1500)

    local ok, tiles = pcall(getTiles)
    if not ok or not tiles then
        growtopia.notify("Scan tiles failed!")
        return false
    end

    local emptyTiles = {}
    for _, t in pairs(tiles) do
        if t and t.fg == 0 and t.bg ~= 0 then
            table.insert(emptyTiles, {x=t.x, y=t.y})
        end
    end

    table.sort(emptyTiles, function(a, b)
        if a.y == b.y then return a.x < b.x end
        return a.y < b.y
    end)

    growtopia.notify("Found "..#emptyTiles.." empty tiles!")

    for _, t in ipairs(emptyTiles) do
        if inv(seedID) == 0 then
            growtopia.notify("Seed empty! Going to storage...")
            if not takeSeedFromStorage(seedID) then return false end
            if not gotoWorld(worldStr) then return false end
            sleep(1500)
        end

        safeFindPath(t.x, t.y)
        waitPos(t.x, t.y, 3000)
        sleep(200)

        sendPacketRaw(false, {
            type  = 3,
            value = seedID,
            px    = t.x,
            py    = t.y,
            x     = t.x * 32 + 16,
            y     = t.y * 32 + 16
        })

        -- Tunggu fg berubah dari 0
        local timeout = 0
        while timeout < 3000 do
            local tt = tile.getTile(t.x, t.y)
            if tt and tt.fg ~= 0 then break end
            sleep(100)
            timeout = timeout + 100
        end
        sleep(100)
    end

    growtopia.notify("Done planting "..worldStr)
    return true
end

addHook(function(type, pkt)
    if type == 2 and pkt then
        if pkt:find("/start") then
            if not _G.running then
                _G.running = true
                editToggle("ModFly", true)
                growtopia.notify("Auto Plant Started!")
            else
                growtopia.notify("Already running!")
            end
            return true
        elseif pkt:find("/stop") then
            _G.running = false
            editToggle("ModFly", false)
            growtopia.notify("Auto Plant Stopped!")
            return true
        end
    end
    return false
end, "onSendPacket")

applyHook()

growtopia.notify("Auto Plant Ready! /start to begin, /stop to stop")

runThread(function()
    while true do
        if _G.running and not _G.busy then
            _G.busy = true
            for _, entry in ipairs(plant_worlds) do
                if not _G.running then break end
                local worldStr = entry[1]
                local seedID   = entry[2]
                if inv(seedID) == 0 then
                    takeSeedFromStorage(seedID)
                end
                plantWorld(worldStr, seedID)
            end
            _G.busy = false
            growtopia.notify("All worlds planted!")
            sleep(10000)
        end
        sleep(1000)
    end
end)