Config = {}

Config.Framework = 'auto' -- 'esx', 'qb', 'auto'
Config.Locale = 'de'
Config.Debug = false

Config.Currency = '$'
Config.CompanyCreateFee = 25000
Config.MaxCompaniesPerPlayer = 2
Config.MaxEmployeesPerCompany = 40
Config.PayoutIntervalMinutes = 30
Config.ShiftTracking = true
Config.RequireBusinessLicense = true

Config.Tax = {
    Enabled = true,
    CorporateTaxPercent = 8, -- auf periodischen Nettoumsatz
    PayrollTaxPercent = 3, -- auf Lohnsumme
    RentPerCycle = 1500,
    RentCycleMinutes = 60,
    BankruptcyThreshold = -15000,
    BankruptcyGraceCycles = 3
}

Config.Licenses = {
    default = {
        item = 'gewerbeschein',
        label = 'Gewerbeschein'
    },
    illegal = {
        item = 'shadow_permit',
        label = 'Schattenlizenz'
    }
}

Config.Ranks = {
    owner = {
        label = 'Chef',
        permissions = {'all'},
        salary = 0
    },
    manager = {
        label = 'Manager',
        permissions = {
            'employee.hire',
            'employee.fire',
            'employee.promote',
            'finance.invoice.create',
            'finance.withdraw',
            'contract.create'
        },
        salary = 1200
    },
    worker = {
        label = 'Arbeiter',
        permissions = {
            'finance.invoice.create',
            'shift.start',
            'shift.stop'
        },
        salary = 650
    },
    trainee = {
        label = 'Azubi',
        permissions = {'shift.start', 'shift.stop'},
        salary = 350
    }
}

Config.Branches = {
    taxi = {
        label = 'Taxi',
        legal = true,
        payoutRange = {180, 450},
        description = 'NPC- und Spieler-Transporte'
    },
    mechanic = {
        label = 'Mechaniker',
        legal = true,
        payoutRange = {250, 1200},
        description = 'Reparaturen und Tuning'
    },
    restaurant = {
        label = 'Restaurant',
        legal = true,
        payoutRange = {120, 650},
        description = 'Speisen produzieren und verkaufen'
    },
    security = {
        label = 'Security',
        legal = true,
        payoutRange = {300, 900},
        description = 'Spieler und Events absichern'
    },
    illegal = {
        label = 'Illegale Organisation',
        legal = false,
        payoutRange = {500, 2500},
        description = 'Geldwaesche und Schwarzmarkt'
    }
}

Config.CompanyOffices = {
    vector3(-544.25, -204.18, 38.21), -- Innenstadt Office
    vector3(-268.17, -962.09, 31.22), -- Gewerbeamt
    vector3(1126.74, -3194.12, -40.39) -- Untergrund Lager
}

Config.UI = {
    UseOxInput = true,
    UseContextMenus = true,
    TabletCommand = 'firma'
}

Config.Webhooks = {
    Enabled = false,
    URL = '',
    Username = 'Firmensystem',
    Avatar = ''
}

Config.Levels = {
    { level = 1, turnoverNeeded = 0, employeeLimitBonus = 0, taxBonus = 0 },
    { level = 2, turnoverNeeded = 25000, employeeLimitBonus = 5, taxBonus = 1 },
    { level = 3, turnoverNeeded = 85000, employeeLimitBonus = 10, taxBonus = 2 },
    { level = 4, turnoverNeeded = 200000, employeeLimitBonus = 20, taxBonus = 3 }
}

Config.Advertising = {
    Enabled = true,
    BasePrice = 1500,
    DurationMinutes = 120
}

Config.Cooperations = {
    Enabled = true,
    MaxActive = 4
}
