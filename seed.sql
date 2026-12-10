-- Sample data for the Wiremit transfers service.
-- All people, emails and phone numbers are made up.
--
-- Dates are relative to now(), so the queries in queries.sql always have
-- something to show, whenever this file is loaded.
--
-- Every fee follows the rule: 3% of the amount, minimum USD 2.00.

INSERT INTO customers (full_name, email, phone) VALUES
    ('Tendai Moyo',       'tendai.moyo@example.com',       '+263770000001'),  -- id 1
    ('Rutendo Chikwanha', 'rutendo.chikwanha@example.com', '+263770000002'),  -- id 2
    ('Farai Ncube',       'farai.ncube@example.com',       '+263770000003'),  -- id 3
    ('Chipo Banda',       'chipo.banda@example.com',       '+263770000004');  -- id 4, never sends

INSERT INTO recipients (customer_id, full_name, phone, country) VALUES
    (1, 'Nyasha Moyo',      '+263780000001', 'ZW'),  -- id 1
    (1, 'Tatenda Moyo',     '+263780000002', 'ZW'),  -- id 2
    (2, 'Kudzai Chikwanha', '+263780000003', 'ZW'),  -- id 3
    (3, 'Simba Ncube',      '+260970000004', 'ZM'),  -- id 4
    (4, 'Rufaro Banda',     '+263780000005', 'ZW');  -- id 5

INSERT INTO transfers (customer_id, recipient_id, amount, fee, total, status, created_at, updated_at) VALUES
    -- Tendai
    (1, 1,  100.00,  3.00,  103.00, 'PAID',      now() - interval '5 hours',    now() - interval '5 hours'),
    (1, 2,  250.00,  7.50,  257.50, 'PAID',      now() - interval '4 hours',    now() - interval '4 hours'),
    (1, 1,   50.00,  2.00,   52.00, 'PENDING',   now() - interval '3 hours',    now() - interval '3 hours'),
    (1, 2,   75.00,  2.25,   77.25, 'PENDING',   now() - interval '20 minutes', now() - interval '20 minutes'),
    (1, 1,   45.00,  2.00,   47.00, 'PAID',      now() - interval '45 days',    now() - interval '45 days'),
    -- Rutendo
    (2, 3, 1000.00, 30.00, 1030.00, 'PAID',      now() - interval '6 hours',    now() - interval '6 hours'),
    (2, 3,   66.67,  2.00,   68.67, 'FAILED',    now() - interval '5 hours',    now() - interval '5 hours'),
    (2, 3,  500.00, 15.00,  515.00, 'PENDING',   now() - interval '2 hours',    now() - interval '2 hours'),
    (2, 3,   10.00,  2.00,   12.00, 'CANCELLED', now() - interval '90 minutes', now() - interval '80 minutes'),
    -- Farai
    (3, 4,  120.00,  3.60,  123.60, 'PAID',      now() - interval '8 hours',    now() - interval '8 hours'),
    (3, 4,  300.00,  9.00,  309.00, 'PENDING',   now() - interval '10 minutes', now() - interval '10 minutes'),
    (3, 4,  800.00, 24.00,  824.00, 'PAID',      now() - interval '40 days',    now() - interval '40 days');
