local Companies = {}
local ShiftSessions = {}

local function debugLog(...)
    if Config.Debug then
        print('[firma]', ...)
    end
end

local function sendWebhook(title, description)
    if not Config.Webhooks.Enabled or Config.Webhooks.URL == '' then return end
    PerformHttpRequest(Config.Webhooks.URL, function() end, 'POST', json.encode({
        username = Config.Webhooks.Username,
        avatar_url = Config.Webhooks.Avatar,
        embeds = {
            {
                title = title,
                description = description,
                color = 3066993,
                footer = { text = os.date('%d.%m.%Y %H:%M:%S') }
            }
        }
    }), { ['Content-Type'] = 'application/json' })
end

local function getTaxBonus(level)
    local bonus = 0
    for _, entry in ipairs(Config.Levels) do
        if level >= entry.level then bonus = entry.taxBonus end
    end
    return bonus
end

local function getEmployeeLimit(level)
    local base = Config.MaxEmployeesPerCompany
    local extra = 0
    for _, entry in ipairs(Config.Levels) do
        if level >= entry.level then extra = entry.employeeLimitBonus end
    end
    return base + extra
end

local function getCompanyForMember(companyId, identifier)
    local company = Companies[companyId]
    if not company then return nil end
    local member = company.members[identifier]
    return company, member
end

local function refreshCompanyCache(companyId)
    local company = MySQL.single.await('SELECT * FROM companies WHERE id = ?', { companyId })
    if not company then
        Companies[companyId] = nil
        return
    end

    company.members = {}
    local members = MySQL.query.await('SELECT * FROM company_employees WHERE company_id = ?', { companyId })
    for _, m in ipairs(members) do
        company.members[m.identifier] = m
    end

    Companies[companyId] = company
end

local function loadCompanies()
    local rows = MySQL.query.await('SELECT id FROM companies')
    for _, row in ipairs(rows) do
        refreshCompanyCache(row.id)
    end
    debugLog(('Loaded %s companies'):format(#rows))
end

local function canManage(company, member, permission)
    if not company or not member then return false end
    local rank = Utils.GetRank(member.rank)
    if not rank then return false end
    return Utils.HasPermission(rank.permissions, permission)
end

local function createFinanceEntry(companyId, entryType, amount, reason, actor)
    MySQL.insert.await([[
        INSERT INTO company_finances (company_id, entry_type, amount, reason, actor_identifier)
        VALUES (?, ?, ?, ?, ?)
    ]], { companyId, entryType, amount, reason, actor or 'system' })
end

local function updateLevel(companyId)
    local company = Companies[companyId]
    if not company then return end

    local nextLevel = company.level
    for _, lvl in ipairs(Config.Levels) do
        if company.total_turnover >= lvl.turnoverNeeded then
            nextLevel = lvl.level
        end
    end

    if nextLevel ~= company.level then
        MySQL.update.await('UPDATE companies SET level = ? WHERE id = ?', { nextLevel, companyId })
        company.level = nextLevel
        sendWebhook('Firmen-Level', ('Firma %s ist jetzt Level %s'):format(company.name, nextLevel))
    end
end

local function companyTick()
    for companyId, company in pairs(Companies) do
        local salaries = MySQL.query.await('SELECT salary FROM company_employees WHERE company_id = ?', { companyId })
        local payroll = 0
        for _, row in ipairs(salaries) do payroll = payroll + (row.salary or 0) end

        local levelTaxBonus = getTaxBonus(company.level or 1)
        local corporatePercent = math.max((Config.Tax.CorporateTaxPercent or 0) - levelTaxBonus, 0)
        local payrollTax = math.floor(payroll * (Config.Tax.PayrollTaxPercent / 100))
        local corporateTax = math.floor(math.max(company.period_income - company.period_expense, 0) * (corporatePercent / 100))
        local rent = Config.Tax.RentPerCycle

        local total = payroll + payrollTax + corporateTax + rent

        MySQL.update.await([[
            UPDATE companies
            SET balance = balance - ?, period_income = 0, period_expense = 0,
                debt_cycles = CASE WHEN balance - ? <= ? THEN debt_cycles + 1 ELSE 0 END
            WHERE id = ?
        ]], { total, total, Config.Tax.BankruptcyThreshold, companyId })

        createFinanceEntry(companyId, 'expense', -total, ('Fixkosten: Lohn %s, Steuer %s, Miete %s'):format(payroll, payrollTax + corporateTax, rent), 'system')

        refreshCompanyCache(companyId)
        company = Companies[companyId]
        if company and company.debt_cycles >= Config.Tax.BankruptcyGraceCycles then
            MySQL.update.await('UPDATE companies SET status = ? WHERE id = ?', { 'bankrupt', companyId })
            sendWebhook('Insolvenz', ('Firma %s wurde als insolvent markiert.'):format(company.name))
            refreshCompanyCache(companyId)
        end
    end
end

lib.callback.register('firma:getPlayerCompanies', function(source)
    local identifier = Framework.GetIdentifier(source)
    if not identifier then return {} end

    local companies = MySQL.query.await([[
        SELECT c.*, e.rank, e.salary
        FROM company_employees e
        JOIN companies c ON c.id = e.company_id
        WHERE e.identifier = ? AND c.status != 'closed'
    ]], { identifier })

    for _, company in ipairs(companies) do
        company.employeeLimit = getEmployeeLimit(company.level or 1)
    end

    return companies
end)

lib.callback.register('firma:getCompanyDashboard', function(source, companyId)
    local identifier = Framework.GetIdentifier(source)
    local company, member = getCompanyForMember(companyId, identifier)
    if not company or not member then return nil end

    local finance = MySQL.query.await([[
        SELECT entry_type, amount, reason, created_at
        FROM company_finances
        WHERE company_id = ?
        ORDER BY created_at DESC
        LIMIT 25
    ]], { companyId })

    local employees = MySQL.query.await([[
        SELECT identifier, name, rank, salary, hired_at, on_shift
        FROM company_employees
        WHERE company_id = ?
        ORDER BY FIELD(rank, 'owner','manager','worker','trainee'), hired_at ASC
    ]], { companyId })

    local invoices = MySQL.query.await([[
        SELECT id, target_identifier, amount, reason, paid, due_date
        FROM company_invoices
        WHERE company_id = ?
        ORDER BY id DESC LIMIT 25
    ]], { companyId })

    return {
        company = company,
        member = member,
        finance = finance,
        employees = employees,
        invoices = invoices,
        employeeLimit = getEmployeeLimit(company.level or 1)
    }
end)

RegisterNetEvent('firma:createCompany', function(payload)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local name = payload.name and payload.name:gsub('^%s*(.-)%s*$', '%1') or ''
    local branch = payload.branch
    local office = payload.office

    if name == '' or #name > 48 then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Ungueltiger Firmenname.' })
    end

    if not Config.Branches[branch] then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Ungueltige Branche.' })
    end

    if not office then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Bitte einen Firmensitz waehlen.' })
    end

    local ownedCount = MySQL.scalar.await('SELECT COUNT(*) FROM companies WHERE owner_identifier = ? AND status != ?', { identifier, 'closed' })
    if ownedCount >= Config.MaxCompaniesPerPlayer then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Firmenlimit erreicht.' })
    end

    local licenseCfg = Config.Branches[branch].legal and Config.Licenses.default or Config.Licenses.illegal
    if Config.RequireBusinessLicense and not Framework.HasItem(src, licenseCfg.item) then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = ('Lizenz fehlt: %s'):format(licenseCfg.label) })
    end

    if Framework.GetMoney(src, 'bank') < Config.CompanyCreateFee then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Nicht genug Geld auf der Bank.' })
    end

    Framework.RemoveMoney(src, Config.CompanyCreateFee, 'bank')

    local id = MySQL.insert.await([[
        INSERT INTO companies (name, branch, owner_identifier, office_json, balance, level, total_turnover, period_income, period_expense, debt_cycles, status)
        VALUES (?, ?, ?, ?, 0, 1, 0, 0, 0, 0, 'active')
    ]], { name, branch, identifier, json.encode(office) })

    local playerName = Framework.GetName(src)
    MySQL.insert.await([[
        INSERT INTO company_employees (company_id, identifier, name, rank, salary, on_shift)
        VALUES (?, ?, ?, 'owner', 0, 0)
    ]], { id, identifier, playerName })

    createFinanceEntry(id, 'expense', -Config.CompanyCreateFee, 'Firmenregistrierung', identifier)
    refreshCompanyCache(id)
    sendWebhook('Firma gegruendet', ('%s (%s) hat %s gegruendet [%s]'):format(playerName, identifier, name, branch))

    TriggerClientEvent('ox_lib:notify', src, { type = 'success', description = 'Firma erfolgreich registriert.' })
end)

RegisterNetEvent('firma:deposit', function(companyId, amount)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)
    amount = math.floor(tonumber(amount) or 0)

    if not company or not member or amount <= 0 then return end
    if Framework.GetMoney(src, 'bank') < amount then return end

    Framework.RemoveMoney(src, amount, 'bank')
    MySQL.update.await('UPDATE companies SET balance = balance + ?, period_income = period_income + ?, total_turnover = total_turnover + ? WHERE id = ?', { amount, amount, amount, companyId })
    createFinanceEntry(companyId, 'income', amount, 'Einzahlung', identifier)
    refreshCompanyCache(companyId)
    updateLevel(companyId)
end)

RegisterNetEvent('firma:withdraw', function(companyId, amount)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)
    amount = math.floor(tonumber(amount) or 0)

    if not company or not canManage(company, member, 'finance.withdraw') or amount <= 0 then return end
    if company.balance < amount then return end

    MySQL.update.await('UPDATE companies SET balance = balance - ?, period_expense = period_expense + ? WHERE id = ?', { amount, amount, companyId })
    Framework.AddMoney(src, amount, 'bank')
    createFinanceEntry(companyId, 'expense', -amount, 'Auszahlung', identifier)
    refreshCompanyCache(companyId)
end)

RegisterNetEvent('firma:employee:setRank', function(companyId, targetIdentifier, rank)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)

    if not company or not canManage(company, member, 'employee.promote') then return end
    if not Config.Ranks[rank] then return end
    if targetIdentifier == company.owner_identifier then return end

    MySQL.update.await('UPDATE company_employees SET rank = ?, salary = ? WHERE company_id = ? AND identifier = ?', {
        rank,
        Config.Ranks[rank].salary,
        companyId,
        targetIdentifier
    })
    sendWebhook('Mitarbeiter-Rang', ('%s in %s auf %s gesetzt'):format(targetIdentifier, company.name, rank))
    refreshCompanyCache(companyId)
end)

RegisterNetEvent('firma:employee:fire', function(companyId, targetIdentifier)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)

    if not company or not canManage(company, member, 'employee.fire') then return end
    if targetIdentifier == company.owner_identifier then return end

    MySQL.update.await('DELETE FROM company_employees WHERE company_id = ? AND identifier = ?', { companyId, targetIdentifier })
    sendWebhook('Mitarbeiter entlassen', ('%s wurde aus %s entlassen'):format(targetIdentifier, company.name))
    refreshCompanyCache(companyId)
end)

RegisterNetEvent('firma:employee:hire', function(companyId, targetServerId, rank)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)
    local targetId = tonumber(targetServerId)

    if not company or not canManage(company, member, 'employee.hire') then return end
    if not targetId or not GetPlayerName(targetId) then return end

    local employeeLimit = getEmployeeLimit(company.level or 1)
    local employeeCount = MySQL.scalar.await('SELECT COUNT(*) FROM company_employees WHERE company_id = ?', { companyId })
    if employeeCount >= employeeLimit then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Mitarbeiterlimit erreicht.' })
    end

    rank = Config.Ranks[rank] and rank or 'trainee'
    local targetIdentifier = Framework.GetIdentifier(targetId)
    local targetName = Framework.GetName(targetId)

    MySQL.insert.await([[
        INSERT INTO company_employees (company_id, identifier, name, rank, salary, on_shift)
        VALUES (?, ?, ?, ?, ?, 0)
        ON DUPLICATE KEY UPDATE name = VALUES(name), rank = VALUES(rank), salary = VALUES(salary)
    ]], { companyId, targetIdentifier, targetName, rank, Config.Ranks[rank].salary })

    sendWebhook('Mitarbeiter eingestellt', ('%s wurde in %s als %s eingestellt'):format(targetName, company.name, rank))
    refreshCompanyCache(companyId)
end)

RegisterNetEvent('firma:toggleShift', function(companyId, inShift)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)
    if not company or not member then return end

    local desired = inShift and 1 or 0
    MySQL.update.await('UPDATE company_employees SET on_shift = ? WHERE company_id = ? AND identifier = ?', {
        desired, companyId, identifier
    })

    if inShift then
        ShiftSessions[identifier] = os.time()
    else
        local started = ShiftSessions[identifier]
        if started then
            local minutes = math.floor((os.time() - started) / 60)
            MySQL.insert.await([[
                INSERT INTO company_shifts (company_id, identifier, started_at, ended_at, duration_minutes)
                VALUES (?, ?, FROM_UNIXTIME(?), NOW(), ?)
            ]], { companyId, identifier, started, minutes })
        end
        ShiftSessions[identifier] = nil
    end

    refreshCompanyCache(companyId)
end)

RegisterNetEvent('firma:createInvoice', function(companyId, targetServerId, amount, reason)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)

    amount = math.floor(tonumber(amount) or 0)
    if not company or not canManage(company, member, 'finance.invoice.create') or amount <= 0 then return end

    local targetId = tonumber(targetServerId)
    if not targetId or not GetPlayerName(targetId) then return end

    local targetIdentifier = Framework.GetIdentifier(targetId)
    MySQL.insert.await([[
        INSERT INTO company_invoices (company_id, issuer_identifier, target_identifier, amount, reason, due_date)
        VALUES (?, ?, ?, ?, ?, DATE_ADD(NOW(), INTERVAL 3 DAY))
    ]], { companyId, identifier, targetIdentifier, amount, reason or 'Dienstleistung' })

    TriggerClientEvent('ox_lib:notify', targetId, {
        type = 'inform',
        description = ('Neue Rechnung von %s ueber %s'):format(company.name, Utils.FormatCurrency(amount))
    })
end)

lib.callback.register('firma:getOpenInvoices', function(source)
    local identifier = Framework.GetIdentifier(source)
    return MySQL.query.await([[
        SELECT i.id, i.company_id, c.name as company_name, i.amount, i.reason, i.due_date
        FROM company_invoices i
        JOIN companies c ON c.id = i.company_id
        WHERE i.target_identifier = ? AND i.paid = 0
        ORDER BY i.id DESC
    ]], { identifier })
end)

RegisterNetEvent('firma:payInvoice', function(invoiceId)
    local src = source
    local identifier = Framework.GetIdentifier(src)

    local invoice = MySQL.single.await('SELECT * FROM company_invoices WHERE id = ? AND target_identifier = ? AND paid = 0', { invoiceId, identifier })
    if not invoice then return end
    if Framework.GetMoney(src, 'bank') < invoice.amount then return end

    Framework.RemoveMoney(src, invoice.amount, 'bank')
    MySQL.update.await('UPDATE company_invoices SET paid = 1, paid_at = NOW() WHERE id = ?', { invoiceId })
    MySQL.update.await('UPDATE companies SET balance = balance + ?, period_income = period_income + ?, total_turnover = total_turnover + ? WHERE id = ?', {
        invoice.amount, invoice.amount, invoice.amount, invoice.company_id
    })
    createFinanceEntry(invoice.company_id, 'income', invoice.amount, ('Rechnung bezahlt: %s'):format(invoice.reason), identifier)
    refreshCompanyCache(invoice.company_id)
    updateLevel(invoice.company_id)
end)

RegisterNetEvent('firma:createContract', function(companyId, targetServerId, contractType, payload)
    local src = source
    local identifier = Framework.GetIdentifier(src)
    local company, member = getCompanyForMember(companyId, identifier)
    if not company or not canManage(company, member, 'contract.create') then return end

    local targetId = tonumber(targetServerId)
    if not targetId or not GetPlayerName(targetId) then return end

    local targetIdentifier = Framework.GetIdentifier(targetId)
    local contractId = MySQL.insert.await([[
        INSERT INTO company_contracts (company_id, contract_type, payload_json, issuer_identifier, target_identifier, status)
        VALUES (?, ?, ?, ?, ?, 'pending')
    ]], { companyId, contractType, json.encode(payload or {}), identifier, targetIdentifier })

    TriggerClientEvent('firma:receiveContract', targetId, {
        id = contractId,
        company = company.name,
        contractType = contractType,
        payload = payload
    })
end)

RegisterNetEvent('firma:contract:response', function(contractId, accepted)
    local src = source
    local identifier = Framework.GetIdentifier(src)

    local contract = MySQL.single.await('SELECT * FROM company_contracts WHERE id = ? AND target_identifier = ? AND status = ?', {
        contractId, identifier, 'pending'
    })

    if not contract then return end

    local newStatus = accepted and 'accepted' or 'declined'
    MySQL.update.await('UPDATE company_contracts SET status = ?, signed_at = NOW() WHERE id = ?', { newStatus, contractId })
end)

CreateThread(function()
    Wait(1500)
    loadCompanies()

    while true do
        Wait((Config.Tax.RentCycleMinutes or 60) * 60000)
        companyTick()
    end
end)

CreateThread(function()
    while true do
        Wait((Config.PayoutIntervalMinutes or 30) * 60000)
        local rows = MySQL.query.await([[
            SELECT ce.company_id, ce.identifier, ce.salary, c.balance, c.name
            FROM company_employees ce
            JOIN companies c ON c.id = ce.company_id
            WHERE ce.on_shift = 1 AND ce.salary > 0 AND c.status = 'active'
        ]])

        for _, row in ipairs(rows) do
            if row.balance >= row.salary then
                MySQL.update.await('UPDATE companies SET balance = balance - ?, period_expense = period_expense + ? WHERE id = ?', {
                    row.salary, row.salary, row.company_id
                })

                local target = nil
                for _, playerId in ipairs(GetPlayers()) do
                    if Framework.GetIdentifier(tonumber(playerId)) == row.identifier then
                        target = tonumber(playerId)
                        break
                    end
                end

                if target then
                    Framework.AddMoney(target, row.salary, 'bank')
                    TriggerClientEvent('ox_lib:notify', target, {
                        type = 'success',
                        description = ('Lohn von %s erhalten: %s'):format(row.name, Utils.FormatCurrency(row.salary))
                    })
                end

                createFinanceEntry(row.company_id, 'expense', -row.salary, ('Lohnzahlung an %s'):format(row.identifier), 'system')
            end
        end

        for companyId in pairs(Companies) do refreshCompanyCache(companyId) end
    end
end)
