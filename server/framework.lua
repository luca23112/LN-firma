Framework = {}
local frameworkName
local ESX
local QBCore

CreateThread(function()
    if Config.Framework == 'esx' or (Config.Framework == 'auto' and GetResourceState('es_extended') == 'started') then
        frameworkName = 'esx'
        ESX = exports['es_extended']:getSharedObject()
    elseif Config.Framework == 'qb' or (Config.Framework == 'auto' and GetResourceState('qb-core') == 'started') then
        frameworkName = 'qb'
        QBCore = exports['qb-core']:GetCoreObject()
    else
        frameworkName = 'standalone'
        print('[firma] WARN: Kein ESX/QBCore erkannt. Einige Features sind eingeschraenkt.')
    end

    Framework.Name = frameworkName
end)

function Framework.GetIdentifier(src)
    if frameworkName == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        return xPlayer and xPlayer.identifier
    elseif frameworkName == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        return player and player.PlayerData.citizenid
    end
    return GetPlayerIdentifier(src, 0)
end

function Framework.GetName(src)
    if frameworkName == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        return xPlayer and xPlayer.getName() or ('Spieler-%s'):format(src)
    elseif frameworkName == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if player then
            local info = player.PlayerData.charinfo
            return (info.firstname or 'Unbekannt') .. ' ' .. (info.lastname or '')
        end
    end

    return GetPlayerName(src) or ('Spieler-%s'):format(src)
end

function Framework.GetMoney(src, account)
    account = account or 'bank'
    if frameworkName == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return 0 end
        if account == 'bank' then
            return xPlayer.getAccount('bank').money
        end
        return xPlayer.getMoney()
    elseif frameworkName == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return 0 end
        return player.PlayerData.money[account] or 0
    end
    return 0
end

function Framework.RemoveMoney(src, amount, account)
    account = account or 'bank'
    if frameworkName == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        if account == 'bank' then
            xPlayer.removeAccountMoney('bank', amount)
        else
            xPlayer.removeMoney(amount)
        end
        return true
    elseif frameworkName == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return false end
        return player.Functions.RemoveMoney(account, amount, 'company-system')
    end
    return false
end

function Framework.AddMoney(src, amount, account)
    account = account or 'bank'
    if frameworkName == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        if account == 'bank' then
            xPlayer.addAccountMoney('bank', amount)
        else
            xPlayer.addMoney(amount)
        end
        return true
    elseif frameworkName == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return false end
        return player.Functions.AddMoney(account, amount, 'company-system')
    end
    return false
end

function Framework.HasItem(src, item)
    if frameworkName == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        local invItem = xPlayer and xPlayer.getInventoryItem(item)
        return invItem and invItem.count > 0 or false
    elseif frameworkName == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        local invItem = player and player.Functions.GetItemByName(item)
        return invItem ~= nil
    end
    return true
end
