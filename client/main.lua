local QBX = exports.qbx_core
local PlayerJob = {}
local CurrentTow = nil

-- Player Job Updates
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerJob = QBX:GetPlayerData().job
end)

AddEventHandler('onResourceStart', function(resource)
    if resource == GetCurrentResourceName() then
        PlayerJob = QBX:GetPlayerData().job
    end
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(JobInfo)
    PlayerJob = JobInfo
end)

RegisterNetEvent('QBCore:Client:SetDuty', function(duty)
    PlayerJob.onduty = duty
end)

-- Functions

local function isTowVehicle(vehicle)
    local retval = false
    for k, v in pairs(Config.Vehicles) do
        if GetEntityModel(vehicle) == GetHashKey(k) then
            retval = true
        end
    end
    return retval
end

local function isAllowedJob()
    if not PlayerJob or not PlayerJob.name then return false end
    return Config.AllowedJobs[PlayerJob.name] == true
end

local function getAttachPositionForVehicle(vehicle, targetVehicle)
    local model = GetEntityModel(vehicle)
    local minimum, maximum = GetModelDimensions(GetEntityModel(targetVehicle))
    local size = maximum - minimum
    
    -- Unterschiedliche Positionen je nach Flatbed-Typ
    if model == GetHashKey('slamtruck') then
        return vector3(0.0, -2.0, 0.0 + (size.z * 0.5))
    else
        return vector3(0.0, -2.8, 0.1 + (size.z * 0.5))
    end
end

local function getAttachRotationForVehicle(vehicle)
    local model = GetEntityModel(vehicle)
    if model == GetHashKey('slamtruck') then
        return vector3(0 + 6.5, 0, 0)
    else
        return vector3(0, 0, 0)
    end
end

-- Tow Vehicle Function
local function TowVehicle(targetVehicle)
    local playerPed = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(playerPed, true)

    if not isTowVehicle(vehicle) then
        exports.qbx_core:Notify("Du bist nicht in einem Abschleppfahrzeug", "error")
        return
    end

    if not isAllowedJob() then
        exports.qbx_core:Notify("Du bist nicht berechtigt, Fahrzeuge abzuschleppen", "error")
        return
    end

    if CurrentTow == nil then
        NetworkRequestControlOfEntity(targetVehicle)
        local towPos = GetEntityCoords(vehicle)
        local targetPos = GetEntityCoords(targetVehicle)
        
        if #(towPos - targetPos) < 14.0 then
            if lib.progressBar({
                duration = 5000,
                label = "Fahrzeug wird aufgeladen...",
                useWhileDead = false,
                canCancel = true,
                disable = {
                    move = true,
                    car = true,
                    combat = true,
                },
                anim = {
                    dict = "mini@repair",
                    clip = "fixing_a_ped",
                    flag = 16
                },
            }) then
                local position = getAttachPositionForVehicle(vehicle, targetVehicle)
                local rotation = getAttachRotationForVehicle(vehicle)
                AttachEntityToEntity(targetVehicle, vehicle, GetEntityBoneIndexByName(vehicle, 'bodyshell'), 
                    position.x, position.y, position.z, rotation.x, rotation.y, rotation.z, 1, 1, 0, 1, 0, 1)
                FreezeEntityPosition(targetVehicle, true)
                CurrentTow = targetVehicle
                exports.qbx_core:Notify("Fahrzeug erfolgreich aufgeladen", "success")
            else
                exports.qbx_core:Notify("Abgebrochen", "error")
            end
        else
            exports.qbx_core:Notify("Der Flatbed ist zu weit entfernt", "error")
        end
    end
end

-- Untow Vehicle Function
local function UntowVehicle()
    local playerPed = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(playerPed, true)

    if not isTowVehicle(vehicle) then
        exports.qbx_core:Notify("Du bist nicht in einem Abschleppfahrzeug", "error")
        return
    end

    if not isAllowedJob() then
        exports.qbx_core:Notify("Du bist nicht berechtigt, Fahrzeuge abzuschleppen", "error")
        return
    end

    if CurrentTow ~= nil then
        if lib.progressBar({
            duration = 5000,
            label = "Fahrzeug wird abgeladen...",
            useWhileDead = false,
            canCancel = true,
            disable = {
                move = true,
                car = true,
                combat = true,
            },
            anim = {
                dict = "mini@repair",
                clip = "fixing_a_ped",
                flag = 16
            },
        }) then
            -- Fahrzeug vom Flatbed lösen
            FreezeEntityPosition(CurrentTow, false)
            DetachEntity(CurrentTow, true, true)
            
            -- Unterschiedliche Absetz-Distanz je nach Fahrzeugmodell
            local model = GetEntityModel(vehicle)
            local dropDistance = -10.0 -- Standard für Flatbed
            
            if model == GetHashKey('slamtruck') then
                dropDistance = -8.0 -- Näher für Slamtruck
            end
            
            -- Position hinter dem Flatbed berechnen
            local flatbedCoords = GetEntityCoords(vehicle)
            local flatbedHeading = GetEntityHeading(vehicle)
            local behindOffset = GetOffsetFromEntityInWorldCoords(vehicle, 0.0, dropDistance, 0.0)
            
            -- Fahrzeug hinter dem Flatbed platzieren
            SetEntityCoords(CurrentTow, behindOffset.x, behindOffset.y, behindOffset.z, false, false, false, true)
            SetEntityHeading(CurrentTow, flatbedHeading)
            
            -- Fahrzeug auf den Boden setzen
            SetVehicleOnGroundProperly(CurrentTow)
            
            Wait(100)
            
            -- Sicherstellen dass das Fahrzeug nicht mehr frozen ist
            FreezeEntityPosition(CurrentTow, false)
            
            CurrentTow = nil
            exports.qbx_core:Notify("Fahrzeug erfolgreich abgeladen", "success")
        else
            exports.qbx_core:Notify("Abgebrochen", "error")
        end
    else
        exports.qbx_core:Notify("Kein Fahrzeug geladen", "error")
    end
end

-- ox_target Setup
CreateThread(function()
    exports.ox_target:addGlobalVehicle({
        {
            name = 'tow_vehicle',
            icon = 'fas fa-truck-pickup',
            label = 'Fahrzeug aufladen',
            canInteract = function(entity)
                local playerPed = PlayerPedId()
                local vehicle = GetVehiclePedIsIn(playerPed, true)
                return isAllowedJob() and isTowVehicle(vehicle) and CurrentTow == nil and entity ~= vehicle
            end,
            onSelect = function(data)
                TowVehicle(data.entity)
            end,
        },
        {
            name = 'untow_from_flatbed',
            icon = 'fas fa-unlink',
            label = 'Fahrzeug abladen',
            canInteract = function(entity)
                local playerPed = PlayerPedId()
                local vehicle = GetVehiclePedIsIn(playerPed, true)
                -- Prüfen ob der Spieler im Flatbed sitzt UND ein Fahrzeug geladen ist
                return isAllowedJob() and isTowVehicle(entity) and entity == vehicle and CurrentTow ~= nil
            end,
            onSelect = function(data)
                UntowVehicle()
            end,
        }
    })
end)