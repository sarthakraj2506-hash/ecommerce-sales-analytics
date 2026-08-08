-- =====================================================================
-- ANALYSIS QUERIES — 15 production-style queries
-- Demonstrates: joins, CTEs, window functions, cohort logic, RFM
-- =====================================================================
USE d2c_analytics;

-- ---------------------------------------------------------------
-- Q1. Monthly revenue, orders, AOV (delivered orders only)
-- ---------------------------------------------------------------
SELECT
    DATE_FORMAT(o.order_dt, '%Y-%m')                AS order_month,
    COUNT(DISTINCT o.order_id)                      AS orders,
    ROUND(SUM(oi.qty * oi.unit_price), 0)           AS revenue_inr,
    ROUND(SUM(oi.qty * oi.unit_price)
          / COUNT(DISTINCT o.order_id), 0)          AS aov_inr
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY 1
ORDER BY 1;

-- ---------------------------------------------------------------
-- Q2. Revenue & gross margin by category
-- ---------------------------------------------------------------
SELECT
    p.category,
    ROUND(SUM(oi.qty * oi.unit_price), 0)                            AS revenue,
    ROUND(SUM(oi.qty * (oi.unit_price - p.unit_cost)), 0)            AS gross_profit,
    ROUND(SUM(oi.qty * (oi.unit_price - p.unit_cost))
          / NULLIF(SUM(oi.qty * oi.unit_price), 0) * 100, 1)         AS gm_pct
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
JOIN orders o   ON o.order_id   = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.category
ORDER BY revenue DESC;

-- ---------------------------------------------------------------
-- Q3. MoM revenue growth using LAG()
-- ---------------------------------------------------------------
WITH monthly AS (
    SELECT DATE_FORMAT(o.order_dt, '%Y-%m') AS m,
           SUM(oi.qty * oi.unit_price)      AS rev
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)
SELECT m,
       ROUND(rev, 0)                                          AS revenue,
       ROUND((rev - LAG(rev) OVER (ORDER BY m))
             / NULLIF(LAG(rev) OVER (ORDER BY m), 0) * 100, 1) AS mom_growth_pct
FROM monthly;

-- ---------------------------------------------------------------
-- Q4. Top 10 products by revenue with category rank (RANK)
-- ---------------------------------------------------------------
SELECT *
FROM (
    SELECT p.category, p.product_name,
           ROUND(SUM(oi.qty * oi.unit_price), 0) AS revenue,
           RANK() OVER (PARTITION BY p.category
                        ORDER BY SUM(oi.qty * oi.unit_price) DESC) AS rnk_in_cat
    FROM order_items oi
    JOIN products p ON p.product_id = oi.product_id
    JOIN orders o   ON o.order_id   = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY p.category, p.product_name
) t
WHERE rnk_in_cat <= 3
ORDER BY category, rnk_in_cat;

-- ---------------------------------------------------------------
-- Q5. Repeat purchase rate (customers with 2+ delivered orders)
-- ---------------------------------------------------------------
WITH per_cust AS (
    SELECT customer_id, COUNT(*) AS n_orders
    FROM orders
    WHERE order_status = 'delivered'
    GROUP BY customer_id
)
SELECT
    COUNT(*)                                         AS total_customers,
    SUM(n_orders >= 2)                               AS repeat_customers,
    ROUND(SUM(n_orders >= 2) / COUNT(*) * 100, 1)    AS repeat_rate_pct
FROM per_cust;

-- ---------------------------------------------------------------
-- Q6. Cohort retention matrix (month of first order vs months since)
-- ---------------------------------------------------------------
WITH first_order AS (
    SELECT customer_id,
           DATE_FORMAT(MIN(order_dt), '%Y-%m-01') AS cohort_month
    FROM orders WHERE order_status = 'delivered'
    GROUP BY customer_id
),
activity AS (
    SELECT o.customer_id,
           f.cohort_month,
           TIMESTAMPDIFF(MONTH, f.cohort_month, DATE_FORMAT(o.order_dt, '%Y-%m-01')) AS month_index
    FROM orders o
    JOIN first_order f ON f.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
)
SELECT cohort_month,
       month_index,
       COUNT(DISTINCT customer_id) AS active_customers
FROM activity
GROUP BY cohort_month, month_index
ORDER BY cohort_month, month_index;

-- ---------------------------------------------------------------
-- Q7. RFM segmentation with NTILE
-- ---------------------------------------------------------------
WITH rfm AS (
    SELECT o.customer_id,
           DATEDIFF((SELECT MAX(order_dt) FROM orders), MAX(o.order_dt)) AS recency_days,
           COUNT(DISTINCT o.order_id)                                    AS frequency,
           SUM(oi.qty * oi.unit_price)                                   AS monetary
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY o.customer_id
),
scored AS (
    SELECT customer_id, recency_days, frequency, monetary,
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
           NTILE(5) OVER (ORDER BY frequency)         AS f_score,
           NTILE(5) OVER (ORDER BY monetary)          AS m_score
    FROM rfm
)
SELECT customer_id, recency_days, frequency, ROUND(monetary,0) AS monetary,
       CONCAT(r_score, f_score, m_score) AS rfm_cell,
       CASE
         WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
         WHEN r_score >= 4 AND f_score <= 2 THEN 'New Customers'
         WHEN r_score <= 2 AND f_score >= 4 THEN 'At Risk (was loyal)'
         WHEN r_score <= 2 AND f_score <= 2 THEN 'Hibernating'
         ELSE 'Potential Loyalists'
       END AS segment
FROM scored;

-- ---------------------------------------------------------------
-- Q8. Return rate by category and payment method
-- ---------------------------------------------------------------
SELECT p.category, o.payment_method,
       COUNT(DISTINCT o.order_id)                                        AS orders,
       ROUND(AVG(o.order_status = 'returned') * 100, 1)                  AS return_rate_pct
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p     ON p.product_id = oi.product_id
GROUP BY p.category, o.payment_method
ORDER BY return_rate_pct DESC;

-- ---------------------------------------------------------------
-- Q9. Monthly blended ROAS and TACOS
-- ---------------------------------------------------------------
WITH rev AS (
    SELECT DATE_FORMAT(o.order_dt, '%Y-%m') AS m, SUM(oi.qty*oi.unit_price) AS revenue
    FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered' GROUP BY 1
),
spend AS (
    SELECT DATE_FORMAT(spend_dt, '%Y-%m') AS m, SUM(spend_inr) AS ad_spend
    FROM marketing_spend GROUP BY 1
)
SELECT r.m,
       ROUND(r.revenue, 0)                          AS revenue,
       ROUND(s.ad_spend, 0)                         AS ad_spend,
       ROUND(r.revenue / NULLIF(s.ad_spend,0), 2)   AS blended_roas,
       ROUND(s.ad_spend / NULLIF(r.revenue,0)*100,1) AS tacos_pct
FROM rev r LEFT JOIN spend s ON s.m = r.m
ORDER BY r.m;

-- ---------------------------------------------------------------
-- Q10. CAC by acquisition channel (spend / new customers)
-- ---------------------------------------------------------------
WITH new_cust AS (
    SELECT acq_channel, DATE_FORMAT(first_order_dt, '%Y-%m') AS m, COUNT(*) AS n_new
    FROM customers GROUP BY 1, 2
),
spend AS (
    SELECT channel, DATE_FORMAT(spend_dt, '%Y-%m') AS m, SUM(spend_inr) AS ad_spend
    FROM marketing_spend GROUP BY 1, 2
)
SELECT n.m, n.acq_channel, n.n_new, ROUND(s.ad_spend,0) AS spend,
       ROUND(s.ad_spend / NULLIF(n.n_new,0), 0) AS cac_inr
FROM new_cust n
LEFT JOIN spend s ON s.channel = n.acq_channel AND s.m = n.m
ORDER BY n.m, n.acq_channel;

-- ---------------------------------------------------------------
-- Q11. Customer lifetime value (LTV) by acquisition channel
-- ---------------------------------------------------------------
SELECT c.acq_channel,
       COUNT(DISTINCT c.customer_id)                              AS customers,
       ROUND(SUM(oi.qty * oi.unit_price)
             / COUNT(DISTINCT c.customer_id), 0)                  AS avg_ltv_inr
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id AND o.order_status = 'delivered'
JOIN order_items oi ON oi.order_id   = o.order_id
GROUP BY c.acq_channel
ORDER BY avg_ltv_inr DESC;

-- ---------------------------------------------------------------
-- Q12. Days between 1st and 2nd order (repeat latency) — LEAD()
-- ---------------------------------------------------------------
WITH seq AS (
    SELECT customer_id, order_dt,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_dt) AS rn,
           LEAD(order_dt) OVER (PARTITION BY customer_id ORDER BY order_dt) AS next_dt
    FROM orders WHERE order_status = 'delivered'
)
SELECT ROUND(AVG(DATEDIFF(next_dt, order_dt)), 1) AS avg_days_to_2nd_order
FROM seq WHERE rn = 1 AND next_dt IS NOT NULL;

-- ---------------------------------------------------------------
-- Q13. Pareto: % of revenue from top 20% customers
-- ---------------------------------------------------------------
WITH cust_rev AS (
    SELECT o.customer_id, SUM(oi.qty*oi.unit_price) AS rev
    FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered' GROUP BY 1
),
ranked AS (
    SELECT rev,
           CUME_DIST() OVER (ORDER BY rev DESC) AS pct_rank
    FROM cust_rev
)
SELECT ROUND(SUM(CASE WHEN pct_rank <= 0.2 THEN rev END)
             / SUM(rev) * 100, 1) AS pct_revenue_from_top20pct
FROM ranked;

-- ---------------------------------------------------------------
-- Q14. State-level revenue with running total
-- ---------------------------------------------------------------
WITH st AS (
    SELECT c.state, SUM(oi.qty*oi.unit_price) AS rev
    FROM customers c
    JOIN orders o ON o.customer_id = c.customer_id AND o.order_status='delivered'
    JOIN order_items oi ON oi.order_id = o.order_id
    GROUP BY c.state
)
SELECT state, ROUND(rev,0) AS revenue,
       ROUND(SUM(rev) OVER (ORDER BY rev DESC), 0)             AS running_total,
       ROUND(rev / SUM(rev) OVER () * 100, 1)                  AS pct_of_total
FROM st ORDER BY rev DESC;

-- ---------------------------------------------------------------
-- Q15. Weekday x hour order heatmap source
-- ---------------------------------------------------------------
SELECT DAYNAME(order_dt) AS weekday, HOUR(order_dt) AS hr,
       COUNT(*) AS orders
FROM orders WHERE order_status <> 'cancelled'
GROUP BY DAYNAME(order_dt), DAYOFWEEK(order_dt), HOUR(order_dt)
ORDER BY DAYOFWEEK(order_dt), hr;
