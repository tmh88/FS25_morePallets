-- More Pallets (FS25) - optimised for dedicated servers
-- Original mod by MechNoxer. v1.0.0.1 changes:
--   * No per-call print() spam (keeps the server log small, no disk churn)
--   * Only the limit check is overridden; the game's own PalletSpawner code is
--     left untouched, so it keeps working after game patches
--   * Optional cap per object type via modSettings/FS25_morePallets.xml
--   * Limit logic runs on the server only (clients defer to the server, as in the base game)

MorePallets = {}
MorePallets.MOD_NAME = g_currentModName
MorePallets.MOD_DIR = g_currentModDirectory

-- 0 = unlimited (same behaviour as the original mod)
MorePallets.maxObjects = 0
-- Log a single line each time the object count passes another multiple of this
MorePallets.logStep = 250
MorePallets.lastLoggedStep = {}

if not g_modIsLoaded[MorePallets.MOD_NAME] then
    return
end

-- Optional settings file, read once at load:
--   <profile>/modSettings/FS25_morePallets.xml
--   <morePallets maxObjects="2000" logStep="250" />
function MorePallets.loadSettings()
    local ok, err = pcall(function()
        local path = getUserProfileAppPath() .. "modSettings/FS25_morePallets.xml"
        if not fileExists(path) then
            return
        end

        local xmlFile = XMLFile.loadIfExists("morePalletsSettings", path)
        if xmlFile == nil then
            return
        end

        MorePallets.maxObjects = math.max(0, xmlFile:getInt("morePallets#maxObjects", MorePallets.maxObjects))
        MorePallets.logStep = math.max(0, xmlFile:getInt("morePallets#logStep", MorePallets.logStep))
        xmlFile:delete()
    end)

    if not ok then
        Logging.warning("[MorePallets] Could not read settings file: %s", tostring(err))
    end

    if MorePallets.maxObjects > 0 then
        Logging.info("[MorePallets] Object limit set to %d", MorePallets.maxObjects)
    else
        Logging.info("[MorePallets] Object limit removed (unlimited)")
    end
end

function MorePallets.getCanAddLimitedObjects(slotSystem, superFunc, objectType, numObjects)
    -- Clients never decide this; the server is authoritative
    if not slotSystem.isServer then
        return true
    end

    local limitData = slotSystem.objectLimits[objectType]
    if limitData == nil then
        return false
    end

    local count = #limitData.objects

    local step = MorePallets.logStep
    if step > 0 then
        local currentStep = math.floor(count / step)
        if currentStep > (MorePallets.lastLoggedStep[objectType] or 0) then
            MorePallets.lastLoggedStep[objectType] = currentStep
            Logging.info("[MorePallets] %d limited objects of type '%s' on the map", count, tostring(objectType))
        end
    end

    if MorePallets.maxObjects > 0 then
        return count + (numObjects or 1) <= MorePallets.maxObjects
    end

    return true
end

MorePallets.loadSettings()

SlotSystem.getCanAddLimitedObjects = Utils.overwrittenFunction(SlotSystem.getCanAddLimitedObjects, MorePallets.getCanAddLimitedObjects)
