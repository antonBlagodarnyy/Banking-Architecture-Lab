CREATE DATABASE IF NOT EXISTS banking_lab
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE banking_lab;

CREATE TABLE customers (
    id BIGINT NOT NULL AUTO_INCREMENT,
    document_number VARCHAR(50) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL,
    status VARCHAR(20) NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_customers_document_number UNIQUE (document_number),
    CONSTRAINT uk_customers_email UNIQUE (email),
    CONSTRAINT chk_customers_status CHECK (status IN ('ACTIVE', 'BLOCKED', 'INACTIVE'))
);

CREATE TABLE accounts (
    id BIGINT NOT NULL AUTO_INCREMENT,
    iban VARCHAR(34) NOT NULL,
    type VARCHAR(20) NOT NULL,
    balance DECIMAL(19, 2) NOT NULL,
    currency VARCHAR(3) NOT NULL,
    status VARCHAR(20) NOT NULL,
    customer_id BIGINT NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_accounts_iban UNIQUE (iban),
    CONSTRAINT fk_accounts_customer FOREIGN KEY (customer_id) REFERENCES customers (id),
    CONSTRAINT chk_accounts_type CHECK (type IN ('CURRENT', 'SAVINGS')),
    CONSTRAINT chk_accounts_status CHECK (status IN ('ACTIVE', 'BLOCKED', 'CLOSED')),
    CONSTRAINT chk_accounts_balance_non_negative CHECK (balance >= 0.00)
);

CREATE TABLE transfers (
    id BIGINT NOT NULL AUTO_INCREMENT,
    reference VARCHAR(50) NOT NULL,
    source_account_id BIGINT NOT NULL,
    destination_account_id BIGINT NOT NULL,
    amount DECIMAL(19, 2) NOT NULL,
    concept VARCHAR(255),
    status VARCHAR(20) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_transfers_reference UNIQUE (reference),
    CONSTRAINT fk_transfers_source_account FOREIGN KEY (source_account_id) REFERENCES accounts (id),
    CONSTRAINT fk_transfers_destination_account FOREIGN KEY (destination_account_id) REFERENCES accounts (id),
    CONSTRAINT chk_transfers_different_accounts CHECK (source_account_id <> destination_account_id),
    CONSTRAINT chk_transfers_amount_positive CHECK (amount > 0.00),
    CONSTRAINT chk_transfers_status CHECK (status IN ('COMPLETED', 'REJECTED'))
);

CREATE TABLE transactions (
    id BIGINT NOT NULL AUTO_INCREMENT,
    account_id BIGINT NOT NULL,
    type VARCHAR(20) NOT NULL,
    amount DECIMAL(19, 2) NOT NULL,
    balance_after DECIMAL(19, 2) NOT NULL,
    description VARCHAR(255),
    created_at DATETIME(6) NOT NULL,
    transfer_id BIGINT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_transactions_account FOREIGN KEY (account_id) REFERENCES accounts (id),
    CONSTRAINT fk_transactions_transfer FOREIGN KEY (transfer_id) REFERENCES transfers (id),
    CONSTRAINT chk_transactions_type CHECK (type IN ('CREDIT', 'DEBIT')),
    CONSTRAINT chk_transactions_amount_positive CHECK (amount > 0.00),
    CONSTRAINT chk_transactions_balance_after_non_negative CHECK (balance_after >= 0.00)
);

CREATE INDEX idx_accounts_customer_id ON accounts (customer_id);
CREATE INDEX idx_transactions_account_created_at ON transactions (account_id, created_at);
CREATE INDEX idx_transfers_source_account ON transfers (source_account_id);
CREATE INDEX idx_transfers_destination_account ON transfers (destination_account_id);