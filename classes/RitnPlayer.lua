-- RitnCorePlayer
----------------------------------------------------------------
local crashSite = require(ritnlib.defines.vanilla.crash_site)
local util = require(ritnlib.defines.vanilla.util)
local string = require(ritnlib.defines.string)
local flib = require(ritnlib.defines.other)
----------------------------------------------------------------
local seablock = require(ritnlib.defines.core.mods.seablock)
----------------------------------------------------------------
--- CLASSE DEFINES
----------------------------------------------------------------
RitnCorePlayer = ritnlib.classFactory.newclass(RitnLibPlayer, function(self, LuaPlayer)
    RitnLibPlayer.init(self, LuaPlayer)
    self.object_name = "RitnCorePlayer"
    --------------------------------------------------
    self.data = remote.call('RitnCoreGame', 'get_players')
    self.data_player = remote.call("RitnCoreGame", "get_data", "player")
    self.data_player.index = self.index
    self.data_player.name = self.name
    self.data_player.surface = self.surface.name
    self.data_player.force = self.force.name
    ----
    self.gui_action = {}
    self.lobby_name = ritnlib.defines.core.names.prefix.lobby .. self.name
    self.FORCE_DEFAULT_NAME = ritnlib.defines.core.names.force_default
    ----
    self.clear_item = true -- option
    --------------------------------------------------
end)
----------------------------------------------------------------



-- Override : getSurface()
function RitnCorePlayer:getSurface()
    return RitnCoreSurface(self.surface)
end

-- Override : getForce()
function RitnCorePlayer:getForce()
    return RitnCoreForce(self.force)
end

function RitnCorePlayer:changeSurface()
    if self.data[self.index] == nil then return self end
    self.data[self.index].surface = self.surface.name
    self:update()
    log('> ' .. self.object_name .. ':changeSurface() : ' .. self.surface.name)
    return self
end

function RitnCorePlayer:changeForce()
    if self.data[self.index] == nil then return self end
    self.data[self.index].force = self.force.name
    self:update()
    log('> ' .. self.object_name .. ':changeForce()')
    return self
end

function RitnCorePlayer:init()
    if self.data[self.index] ~= nil then return self end

    self.data[self.index] = self.data_player
    self.data[self.index].connected = self.player.connected

    local nb_players = remote.call('RitnCoreGame', 'get_values', 'players') + 1
    remote.call('RitnCoreGame', 'set_values', 'players', nb_players)

    self:update()

    return self
end

function RitnCorePlayer:new(teleport)
    log('> ' .. self.object_name .. ':new() -> ' .. self.name)
    if self.data[self.index] ~= nil then return self end

    self:init()
    self:createLobby(teleport)

    return self
end

function RitnCorePlayer:online()
    if self.data[self.index] == nil then return self end
    log('> ' .. self.object_name .. ':online()')
    self.data[self.index].connected = self.player.connected
    self:update()
    return self
end

function RitnCorePlayer:isOnline()
    if self.data[self.index] == nil then return false end
    return self.data[self.index].connected
end

function RitnCorePlayer:setOrigine(origine)
    if type(origine) ~= 'string' then return self end
    local surfaces = remote.call("RitnCoreGame", "get_surfaces")
    if surfaces[origine] == nil then return self end
    if self.data[self.index] == nil then return self end

    log('> ' .. self.object_name .. ':setOrigine(' .. origine .. ')')

    self.data[self.index].origine = origine

    self:update()
    return self
end

-- Retourne la map d'origine
function RitnCorePlayer:getOrigine()
    if self.data[self.index] == nil then return "" end
    log('> ' .. self.object_name .. ':getOrigine() -> ' .. tostring(self.data[self.index].origine))
    return self.data[self.index].origine
end

-- Le joueur se trouve-t-il sur sa map d'origine ?
function RitnCorePlayer:isOrigine()
    log('> ' .. self.object_name .. ':isOrigine()')
    return (self:getOrigine() == self.surface.name)
end

-- Est ce que le joueur est propriétaire de sa map d'origine ?
function RitnCorePlayer:isOwner()
    if self.data[self.index] == nil then return false end
    log('> ' .. self.object_name .. ':isOwner()')
    local origine = string.defaultValue(self.data[self.index].origine)
    local player_name = string.defaultValue(self.data[self.index].name)

    return flib.ifElse(string.isEmptyString(origine) or string.isEmptyString(player_name), false,
        (origine == player_name))
end

-- Retourne true si le joueur est actuellement dans la force : "force~default"
function RitnCorePlayer:isForceDefault()
    if self.data[self.index] == nil then return false end
    log('> ' .. self.object_name .. ':isForceDefault()')
    return (self.force.name == self.FORCE_DEFAULT_NAME)
end

-- Le joueur se trouve à son lobby
function RitnCorePlayer:isLobby()
    return self.surface.name == self.lobby_name
end

-- retourne une position selon l'index joueur
function RitnCorePlayer:positionTP(pointOrigine)
    local point = 0.0
    if pointOrigine ~= nil then point = pointOrigine end
    point = point + (0.3 * self.index)
    return point
end

-- create surface lobby
function RitnCorePlayer:createLobby(teleport)
    if script.level.level_name == "freeplay" then
        log('> ' .. self.object_name .. ':createLobby(teleport)')

        local goTeleport = true
        if teleport ~= nil then
            goTeleport = teleport
            log('> ' .. self.object_name .. ':createLobby(teleport) -> teleport = ' .. tostring(goTeleport))
        end

        local LuaSurface = game.get_surface(self.lobby_name)
        local tiles = {}

        -- creation de la surface lobby si elle n'existe pas déjà
        if not LuaSurface then LuaSurface = game.create_surface(self.lobby_name, { width = 2, height = 2 }) end

        -- préparation de la téléportation
        LuaSurface.destroy_decoratives { area = self.area }
        --delete all entities (not character)
        for _, entity in pairs(LuaSurface.find_entities_filtered { type = "character", invert = true, area = self.area }) do
            entity.destroy { raise_destroy = true }
        end

        for x = -1, 1 do
            for y = -1, 1 do
                LuaSurface.set_tiles({ { name = "black-refined-concrete", position = { x, y } } })
            end
        end

        if goTeleport then
            self:teleportLobby()
        end
    end

    return self
end

-- Creation de la surface et force du joueur
function RitnCorePlayer:createSurface()
    log('> ' .. self.object_name .. ':createSurface() -> ' .. self.name)

    --return map_gen_settings
    local map_gen = remote.call("RitnCoreGame", "save_map_settings")

    local LuaSurface = game.create_surface(self.name, map_gen)
    local tiles = {}

    for x = -1, 1 do
        for y = -1, 1 do
            table.insert(tiles, { name = "lab-white", position = { x, y } })
        end
    end

    LuaSurface.set_tiles(tiles)

    --seablock options generated map
    if script.active_mods["SeaBlock"] then
        seablock.startMap(LuaSurface)
    end

    -- init RitnCoreSurface
    RitnCoreSurface(LuaSurface):setAdmin(self.admin):new():setOrigine(self.name)
    self:setOrigine(self.name)

    -- init RitnCoreForce
    log('> ' .. self.object_name .. ':createSurface() => RitnForce:create(' .. self.name .. ')')
    RitnCoreForce:create(self.name)

    -- Teleportation du personnage sur la nouvelle surface
    local origine = self.data[self.index].origine
    self:teleport({ 0, 0 }, origine, nil, nil, true)

    if script.level.level_name ~= "freeplay" then return self end

    --active le site de crash s'il est actif
    if remote.call('freeplay', 'get_disable_crashsite') then
        local surface = game.get_surface(origine)
        surface.daytime = 0.7
        crashSite.create_crash_site(self.data[self.index], { -5, -6 }, nil, util.copy(storage.crashed_debris_items),
            util.copy(storage.crashed_ship_parts))
    end

    return self
end

-- set character active if character existe
function RitnCorePlayer:setActive(value)
    if type(value) ~= "boolean" then return self end

    if self.player.character then
        -- 2.1 : LuaEntity::active n'est plus inscriptible, disabled_by_script le remplace (semantique inversee)
        self.player.character.disabled_by_script = not value
    end

    return self
end

function RitnCorePlayer:teleport(position, surface, optDecalage, pointOrigine, cancelDead)
    local option = false
    local decalage = 0.0
    if optDecalage ~= nil then option = optDecalage end
    if option then decalage = self:positionTP(pointOrigine) end

    if (cancelDead == true and type(self.player.ticks_to_respawn) == 'number') then
        self.player.ticks_to_respawn = nil
    end
    -- on sort explicitement de la vue distante : depuis 2.1.7, teleport() ne le fait plus implicitement
    if self.player.controller_type == defines.controllers.remote then
        self.player.exit_remote_view()
    end
    if position.x and position.y then
        self.player.teleport({ position.x + decalage, position.y + decalage }, surface)
    else
        self.player.teleport({ position[1] + decalage, position[2] + decalage }, surface)
    end

    return self
end

function RitnCorePlayer:teleportLobby()
    log('> ' .. self.object_name .. ':teleportLobby() -> ' .. self.lobby_name)
    --self.force = game.forces[self.FORCE_DEFAULT_NAME] --> fait dans RitnBaseGame (module) lobby
    self:teleport({ 0, 0 }, self.lobby_name, nil, nil, true)

    return self
end

function RitnCorePlayer:clearCursor(item_name, msg_print)
    if self.data[self.index] == nil then return end
    if self.player.cursor_stack.count == 0 then return end

    local LuaItemStack = self.player.cursor_stack
    if LuaItemStack == nil then return end
    if LuaItemStack.valid == false then return end

    if LuaItemStack.name == item_name then
        -- Ne rien faire s'il est sur Nauvis ou sur sa map d'origine
        if self:isOrigine() or self:onNauvis() then return end

        self.player.clear_cursor()
        log('player.clear_cursor()')

        flib.tryCatch(
            function()
                self.player.print(msg_print)
            end
        )
    end
end

function RitnCorePlayer:update()
    remote.call("RitnCoreGame", "set_players", self.data)
    return self
end
