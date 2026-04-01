CREATE TABLE IF NOT EXISTS companies (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(64) NOT NULL,
    branch VARCHAR(32) NOT NULL,
    owner_identifier VARCHAR(80) NOT NULL,
    office_json TEXT NOT NULL,
    balance INT NOT NULL DEFAULT 0,
    level INT NOT NULL DEFAULT 1,
    total_turnover BIGINT NOT NULL DEFAULT 0,
    period_income BIGINT NOT NULL DEFAULT 0,
    period_expense BIGINT NOT NULL DEFAULT 0,
    debt_cycles INT NOT NULL DEFAULT 0,
    status ENUM('active','bankrupt','closed') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_owner_identifier (owner_identifier),
    INDEX idx_branch (branch)
);

CREATE TABLE IF NOT EXISTS company_employees (
    id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    identifier VARCHAR(80) NOT NULL,
    name VARCHAR(80) NOT NULL,
    rank VARCHAR(24) NOT NULL,
    salary INT NOT NULL DEFAULT 0,
    on_shift TINYINT(1) NOT NULL DEFAULT 0,
    hired_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uniq_company_employee (company_id, identifier),
    INDEX idx_identifier (identifier),
    CONSTRAINT fk_company_employees_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS company_finances (
    id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    entry_type ENUM('income','expense') NOT NULL,
    amount INT NOT NULL,
    reason VARCHAR(120) NOT NULL,
    actor_identifier VARCHAR(80) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_company_created (company_id, created_at),
    CONSTRAINT fk_company_finances_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS company_invoices (
    id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    issuer_identifier VARCHAR(80) NOT NULL,
    target_identifier VARCHAR(80) NOT NULL,
    amount INT NOT NULL,
    reason VARCHAR(120) NOT NULL,
    due_date TIMESTAMP NULL,
    paid TINYINT(1) NOT NULL DEFAULT 0,
    paid_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_invoice_target (target_identifier, paid),
    CONSTRAINT fk_company_invoices_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS company_contracts (
    id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    contract_type VARCHAR(50) NOT NULL,
    payload_json JSON NULL,
    issuer_identifier VARCHAR(80) NOT NULL,
    target_identifier VARCHAR(80) NOT NULL,
    status ENUM('pending','accepted','declined','expired') NOT NULL DEFAULT 'pending',
    signed_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_contract_target (target_identifier, status),
    CONSTRAINT fk_company_contracts_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS company_shifts (
    id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    identifier VARCHAR(80) NOT NULL,
    started_at TIMESTAMP NOT NULL,
    ended_at TIMESTAMP NULL,
    duration_minutes INT NOT NULL DEFAULT 0,
    INDEX idx_shift_company (company_id, identifier),
    CONSTRAINT fk_company_shifts_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS company_cooperations (
    id INT AUTO_INCREMENT PRIMARY KEY,
    company_a INT NOT NULL,
    company_b INT NOT NULL,
    title VARCHAR(90) NOT NULL,
    details TEXT NULL,
    status ENUM('active','expired') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uniq_pair (company_a, company_b, title),
    CONSTRAINT fk_company_coop_a FOREIGN KEY (company_a) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_company_coop_b FOREIGN KEY (company_b) REFERENCES companies(id) ON DELETE CASCADE
);
