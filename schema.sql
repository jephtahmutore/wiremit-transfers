-- Wiremit transfers service: database schema (PostgreSQL)
--
-- Three tables:
--   customers   people who send money
--   recipients  people a customer has saved; each recipient belongs to one customer
--   transfers   one row per transfer a customer makes to one of their recipients
--
-- Money is stored as NUMERIC(12, 2), never FLOAT, so cents are exact.

DROP TABLE IF EXISTS transfers;
DROP TABLE IF EXISTS recipients;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    id          BIGSERIAL    PRIMARY KEY,
    full_name   VARCHAR(100) NOT NULL CHECK (length(trim(full_name)) > 0),
    email       VARCHAR(255) NOT NULL UNIQUE,
    phone       VARCHAR(20),
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE recipients (
    id           BIGSERIAL    PRIMARY KEY,
    customer_id  BIGINT       NOT NULL REFERENCES customers (id) ON DELETE CASCADE,
    full_name    VARCHAR(100) NOT NULL CHECK (length(trim(full_name)) > 0),
    phone        VARCHAR(20)  NOT NULL,
    country      CHAR(2)      NOT NULL DEFAULT 'ZW',
    created_at   TIMESTAMPTZ  NOT NULL DEFAULT now(),

    -- Lets transfers point at (recipient, customer) as a pair, see below.
    UNIQUE (id, customer_id)
);

CREATE INDEX recipients_customer_id_idx ON recipients (customer_id);

CREATE TABLE transfers (
    id            BIGSERIAL     PRIMARY KEY,
    customer_id   BIGINT        NOT NULL REFERENCES customers (id),
    recipient_id  BIGINT        NOT NULL,
    amount        NUMERIC(12,2) NOT NULL CHECK (amount BETWEEN 10 AND 1000),
    fee           NUMERIC(12,2) NOT NULL CHECK (fee >= 2),
    total         NUMERIC(12,2) NOT NULL,
    status        VARCHAR(10)   NOT NULL DEFAULT 'PENDING'
                  CHECK (status IN ('PENDING', 'PAID', 'FAILED', 'CANCELLED')),
    created_at    TIMESTAMPTZ   NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ   NOT NULL DEFAULT now(),

    -- The customer pays the amount plus the fee.
    CONSTRAINT transfers_total_check CHECK (total = amount + fee),

    -- The recipient must belong to the same customer. Pointing at the pair
    -- (recipient_id, customer_id) makes the database itself refuse a transfer
    -- to someone else's recipient, even if the API has a bug.
    CONSTRAINT transfers_recipient_belongs_to_customer
        FOREIGN KEY (recipient_id, customer_id) REFERENCES recipients (id, customer_id)
);

-- "A customer's transfers, newest first" (GET /customers/{id}/transfers)
CREATE INDEX transfers_customer_created_idx ON transfers (customer_id, created_at DESC);

-- "PENDING transfers older than 1 hour" (queries.sql, query a). A partial
-- index only holds PENDING rows, so it stays small as PAID rows pile up.
CREATE INDEX transfers_pending_created_idx ON transfers (created_at) WHERE status = 'PENDING';
