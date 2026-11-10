-- Общая информация по каждому клиенту
CREATE OR REPLACE VIEW vw_customer_summary AS
SELECT
    customer_id,
    COUNT(DISTINCT transaction_id) AS total_orders,
    SUM(line_total) AS total_revenue,
    MAX(transaction_date) AS last_order_date
FROM customer_transactions
GROUP BY customer_id;


-- Расчет показателя Recency
CREATE OR REPLACE VIEW vw_rfm_base AS
WITH snapshot AS (
    SELECT
        MAX(transaction_date) AS snapshot_date
    FROM customer_transactions
)
SELECT
    cs.customer_id,
    cs.total_orders AS frequency,
    cs.total_revenue AS monetary,
    cs.last_order_date,
    s.snapshot_date,
    (s.snapshot_date - cs.last_order_date) AS recency_days
FROM vw_customer_summary AS cs
CROSS JOIN snapshot AS s;


-- Расчет RFM-оценок по шкале от 1 до 3
CREATE OR REPLACE VIEW vw_rfm_scores AS
SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    NTILE(3) OVER (
        ORDER BY recency_days ASC
    ) AS r_raw,
    NTILE(3) OVER (
        ORDER BY frequency ASC
    ) AS f_score,
    NTILE(3) OVER (
        ORDER BY monetary ASC
    ) AS m_score
FROM vw_rfm_base;


-- Итоговые оценки и RFM-код
CREATE OR REPLACE VIEW vw_rfm_final AS
SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    (4 - r_raw) AS r_score,
    f_score,
    m_score,
    CONCAT(
        (4 - r_raw),
        f_score,
        m_score
    ) AS rfm_code
FROM vw_rfm_scores;


-- Разделение клиентов на сегменты
CREATE OR REPLACE VIEW vw_rfm_segmented AS
SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    rfm_code,
    CASE
        WHEN r_score = 3 AND f_score = 3 AND m_score = 3
            THEN 'Лучшие клиенты'
        WHEN r_score >= 2 AND f_score = 3
            THEN 'Постоянные клиенты'
        WHEN m_score = 3 AND f_score >= 2
            THEN 'Крупные покупатели'
        WHEN r_score = 1 AND f_score >= 2
            THEN 'Клиенты с риском ухода'
        WHEN r_score = 1 AND f_score = 1
            THEN 'Неактивные клиенты'
        ELSE 'Остальные клиенты'
    END AS segment
FROM vw_rfm_final;
