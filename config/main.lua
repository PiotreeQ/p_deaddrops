Config = {}

-- Language: set once for every pScripts resource in p_bridge/config.lua (Config.Language).
-- A code with no locales/<code>.json falls back to English.
do
    local lang = Bridge and Bridge.Config and Bridge.Config.Language
    lang = type(lang) == 'string' and lang:lower() or 'en'
    if not LoadResourceFile(GetCurrentResourceName(), ('locales/%s.json'):format(lang)) then lang = 'en' end
    Config.Language = lang
end
lib.locale(Config.Language)
-- ox_lib's own language menu switches every resource to its choice: keep p_bridge's
AddEventHandler('ox_lib:setLocale', function() lib.locale(Config.Language) end)

-- Prints what the script is doing
Config.Debug = false

-- Command and key that open the panel (the key can be changed by players in the game's settings)
Config.Command = 'panel'
Config.Key = 'F7'
