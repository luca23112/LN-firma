local function notify(desc, nType)
    lib.notify({
        title = 'Firma',
        description = desc,
        type = nType or 'inform'
    })
end

local function chooseOffice()
    local options = {}
    for i, coords in ipairs(Config.CompanyOffices) do
        options[#options + 1] = {
            label = ('Sitz #%s (%.1f %.1f %.1f)'):format(i, coords.x, coords.y, coords.z),
            value = { x = coords.x, y = coords.y, z = coords.z }
        }
    end

    local input = lib.inputDialog('Firmensitz waehlen', {
        {
            type = 'select',
            label = 'Location',
            options = options,
            required = true
        }
    })

    return input and input[1] or nil
end

local function openCreateCompany()
    local branchOptions = {}
    for key, branch in pairs(Config.Branches) do
        branchOptions[#branchOptions + 1] = {
            label = ('%s - %s'):format(branch.label, branch.description),
            value = key
        }
    end

    local input = lib.inputDialog('Firma gruenden', {
        { type = 'input', label = 'Firmenname', required = true, min = 3, max = 48 },
        { type = 'select', label = 'Branche', required = true, options = branchOptions }
    })

    if not input then return end
    local office = chooseOffice()
    if not office then return notify('Firmensitz wurde nicht gesetzt.', 'error') end

    TriggerServerEvent('firma:createCompany', {
        name = input[1],
        branch = input[2],
        office = office
    })
end

local function openInvoiceMenu(companyId)
    local input = lib.inputDialog('Rechnung erstellen', {
        { type = 'number', label = 'Spieler Server-ID', required = true, min = 1 },
        { type = 'number', label = 'Betrag', required = true, min = 1 },
        { type = 'input', label = 'Grund', required = true, max = 80 }
    })

    if not input then return end
    TriggerServerEvent('firma:createInvoice', companyId, input[1], input[2], input[3])
end

local function openEmployeeMenu(company)
    local dashboard = lib.callback.await('firma:getCompanyDashboard', false, company.id)
    if not dashboard then return end

    local opts = {}
    for _, emp in ipairs(dashboard.employees) do
        opts[#opts + 1] = {
            title = ('%s (%s)'):format(emp.name, emp.rank),
            description = ('Gehalt: %s | Schicht: %s'):format(Utils.FormatCurrency(emp.salary), emp.on_shift == 1 and 'aktiv' or 'inaktiv'),
            onSelect = function()
                local action = lib.inputDialog(('Mitarbeiter: %s'):format(emp.name), {
                    {
                        type = 'select',
                        label = 'Aktion',
                        options = {
                            { label = 'Rang setzen', value = 'rank' },
                            { label = 'Entlassen', value = 'fire' }
                        }
                    }
                })

                if not action then return end

                if action[1] == 'rank' then
                    local rankOptions = {}
                    for key, rank in pairs(Config.Ranks) do
                        rankOptions[#rankOptions + 1] = { label = rank.label, value = key }
                    end

                    local rankInput = lib.inputDialog('Neuer Rang', {
                        { type = 'select', label = 'Rang', options = rankOptions, required = true }
                    })

                    if rankInput then
                        TriggerServerEvent('firma:employee:setRank', company.id, emp.identifier, rankInput[1])
                    end
                elseif action[1] == 'fire' then
                    TriggerServerEvent('firma:employee:fire', company.id, emp.identifier)
                end
            end
        }
    end

    opts[#opts + 1] = {
        title = 'Neuen Mitarbeiter einstellen',
        icon = 'user-plus',
        onSelect = function()
            local rankOptions = {}
            for key, rank in pairs(Config.Ranks) do
                if key ~= 'owner' then
                    rankOptions[#rankOptions + 1] = { label = rank.label, value = key }
                end
            end

            local hireInput = lib.inputDialog('Mitarbeiter einstellen', {
                { type = 'number', label = 'Server-ID', required = true, min = 1 },
                { type = 'select', label = 'Start-Rang', required = true, options = rankOptions }
            })

            if hireInput then
                TriggerServerEvent('firma:employee:hire', company.id, hireInput[1], hireInput[2])
            end
        end
    }

    lib.registerContext({
        id = ('firma_employee_%s'):format(company.id),
        title = ('Mitarbeiter - %s'):format(company.name),
        menu = ('firma_company_%s'):format(company.id),
        options = opts
    })

    lib.showContext(('firma_employee_%s'):format(company.id))
end

local function openFinanceMenu(company)
    local input = lib.inputDialog(('Finanzen - %s'):format(company.name), {
        {
            type = 'select',
            label = 'Aktion',
            required = true,
            options = {
                { label = 'Einzahlen', value = 'deposit' },
                { label = 'Auszahlen', value = 'withdraw' },
                { label = 'Rechnung erstellen', value = 'invoice' }
            }
        },
        {
            type = 'number',
            label = 'Betrag (bei Ein-/Auszahlung)',
            min = 1,
            required = false
        }
    })

    if not input then return end
    if input[1] == 'deposit' then
        TriggerServerEvent('firma:deposit', company.id, input[2])
    elseif input[1] == 'withdraw' then
        TriggerServerEvent('firma:withdraw', company.id, input[2])
    elseif input[1] == 'invoice' then
        openInvoiceMenu(company.id)
    end
end

local function openCompany(company)
    local menuId = ('firma_company_%s'):format(company.id)
    lib.registerContext({
        id = menuId,
        title = ('%s (%s)'):format(company.name, company.branch),
        options = {
            {
                title = 'Dashboard aktualisieren',
                description = 'Zeigt Finanzen, Team und Rechnungen',
                onSelect = function()
                    local dashboard = lib.callback.await('firma:getCompanyDashboard', false, company.id)
                    if not dashboard then return end

                    local text = ('Kontostand: %s\nLevel: %s\nMitarbeiter: %s/%s\nStatus: %s'):format(
                        Utils.FormatCurrency(dashboard.company.balance),
                        dashboard.company.level,
                        #dashboard.employees,
                        dashboard.employeeLimit,
                        dashboard.company.status
                    )

                    notify(text, 'inform')
                end
            },
            {
                title = 'Mitarbeiter verwalten',
                onSelect = function() openEmployeeMenu(company) end
            },
            {
                title = 'Finanzen & Rechnungen',
                onSelect = function() openFinanceMenu(company) end
            },
            {
                title = 'Schicht starten/beenden',
                onSelect = function()
                    local input = lib.inputDialog('Schicht', {
                        {
                            type = 'select',
                            label = 'Status',
                            required = true,
                            options = {
                                { label = 'Schicht starten', value = 'on' },
                                { label = 'Schicht beenden', value = 'off' }
                            }
                        }
                    })

                    if input then
                        TriggerServerEvent('firma:toggleShift', company.id, input[1] == 'on')
                    end
                end
            }
        }
    })

    lib.showContext(menuId)
end

local function openCompanyList()
    local companies = lib.callback.await('firma:getPlayerCompanies', false)
    local options = {
        {
            title = ('Neue Firma gruenden (%s%s)'):format(Config.Currency, Config.CompanyCreateFee),
            icon = 'building',
            onSelect = openCreateCompany
        },
        {
            title = 'Meine offenen Rechnungen',
            icon = 'file-invoice-dollar',
            onSelect = function()
                local invoices = lib.callback.await('firma:getOpenInvoices', false)
                if not invoices or #invoices == 0 then
                    return notify('Keine offenen Rechnungen.', 'success')
                end

                local invoiceOptions = {}
                for _, inv in ipairs(invoices) do
                    invoiceOptions[#invoiceOptions + 1] = {
                        title = ('#%s %s'):format(inv.id, inv.company_name),
                        description = ('%s | %s'):format(Utils.FormatCurrency(inv.amount), inv.reason),
                        onSelect = function()
                            TriggerServerEvent('firma:payInvoice', inv.id)
                        end
                    }
                end

                lib.registerContext({
                    id = 'firma_invoice_menu',
                    title = 'Offene Rechnungen',
                    menu = 'firma_root',
                    options = invoiceOptions
                })
                lib.showContext('firma_invoice_menu')
            end
        }
    }

    for _, company in ipairs(companies) do
        options[#options + 1] = {
            title = company.name,
            description = ('Rolle: %s | Kontostand: %s'):format(company.rank, Utils.FormatCurrency(company.balance)),
            onSelect = function() openCompany(company) end
        }
    end

    lib.registerContext({
        id = 'firma_root',
        title = 'Firmen Tablet',
        options = options
    })

    lib.showContext('firma_root')
end

RegisterNetEvent('firma:receiveContract', function(data)
    local text = ('Firma %s bietet Vertrag (%s) an.\nInhalt: %s'):format(data.company, data.contractType, json.encode(data.payload or {}))
    local confirm = lib.alertDialog({
        header = 'Vertragsangebot',
        content = text,
        centered = true,
        cancel = true,
        labels = { confirm = 'Unterschreiben', cancel = 'Ablehnen' }
    })

    TriggerServerEvent('firma:contract:response', data.id, confirm == 'confirm')
end)

RegisterCommand(Config.UI.TabletCommand, function()
    openCompanyList()
end, false)

RegisterKeyMapping(Config.UI.TabletCommand, 'Firmen-Tablet oeffnen', 'keyboard', 'F7')
