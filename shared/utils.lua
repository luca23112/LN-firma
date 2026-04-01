Utils = {}

function Utils.HasPermission(rankPermissions, permission)
    if not rankPermissions then return false end
    for _, perm in ipairs(rankPermissions) do
        if perm == 'all' or perm == permission then
            return true
        end
    end
    return false
end

function Utils.GetRank(rank)
    return Config.Ranks[rank]
end

function Utils.FormatCurrency(amount)
    return (Config.Currency or '$') .. tostring(math.floor(amount or 0))
end

function Utils.GetBranch(branchKey)
    return Config.Branches[branchKey]
end
