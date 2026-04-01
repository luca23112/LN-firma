# LN-firma - Realistisches Firmen-System (FiveM)

Komplettes Firmen- und Wirtschaftssystem fuer **ESX** und **QBCore** mit:
- Firmengruendung inkl. Gebuehr, Branche und Firmensitz
- Rollen-/Rechte-System fuer Mitarbeiter
- Schicht- und Gehaltsauszahlung
- Firmenkonto, Steuern, Miete, Insolvenz
- Rechnungen (Invoices), Vertraege
- Levelsystem, Kooperations- und Werbe-Basis
- Discord Logging per Webhook

## 1) Installation

1. Resource nach `resources/[local]/LN-firma` kopieren.
2. Sicherstellen, dass Abhaengigkeiten vorhanden sind:
   - `oxmysql`
   - `ox_lib`
   - `es_extended` **oder** `qb-core`
3. SQL importieren:
   - Datei `sql/firma.sql` in deine Datenbank einspielen.
4. `server.cfg` erweitern:

```cfg
ensure oxmysql
ensure ox_lib
ensure LN-firma
```

5. `config.lua` anpassen (Steuern, Gebuehren, Limits, Webhooks, Branchen).

## 2) Nutzung

- Command: `/firma` (oder Taste `F7` via Keymapping)
- Gruendung einer Firma ueber Tablet-Menue
- Mitarbeiterverwaltung, Rechnungen, Ein-/Auszahlungen im gleichen UI
- Rechnungen als Kunde im Menue einsehbar und bezahlbar

## 3) Wichtige Konfigurationsbereiche

- `Config.CompanyCreateFee`: Gruendungsgebuehr
- `Config.Tax`: Steuer-/Miet-/Insolvenzlogik
- `Config.Ranks`: Rollen, Rechte, Standardgehaelter
- `Config.Branches`: Branchen inkl. legal/illegal Einstufung
- `Config.Levels`: Wachstumsstufen mit Boni
- `Config.Webhooks`: Discord Audit Logs

## 4) ESX/QBCore-Kompatibilitaet

- Auto-Erkennung via `Config.Framework = 'auto'`
- Identifiers:
  - ESX: `identifier`
  - QBCore: `citizenid`
- Geldkonto standardmaessig `bank`

## 5) Erweiterungen (bereits vorbereitet)

- Werbesystem (Config + Datenhaltung)
- Firmenkooperationen (eigene SQL-Tabelle)
- Illegale Firmen mit separater Lizenz
- Vertragsworkflow (pending/accepted/declined)

## 6) Sicherheit

- Rechtepruefung pro Aktion anhand von Rollenpermissions
- Datenbankseitige Trennung von Firmen-/Spielerkonten
- Webhook-Logging fuer kritische Events

## 7) Hinweise

- Bei sehr grossen Servern empfiehlt sich zusaetzliches Caching & Query-Batching.
- Optional koennen einzelne Branchen-Features (z. B. Taxi NPC Jobs) als Submodule ausgelagert werden.
