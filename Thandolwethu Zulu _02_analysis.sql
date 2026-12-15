-- SIZWE COFFEE (PTY) LTD | FY2025 FINAL CAPSTONE
-- File: 02_analysis.sql
-- Platform: Databricks SQL
-- Financial year: 1 July 2024 to 30 June 2025
-- FY2024 comparison: 1 July 2023 to 30 June 2024
--
-- IMPORTANT:
-- 1. Run sections in order where practical.
-- 2. The script uses the confirmed table names in workspace.default.
-- 3. `p_invoices` is the actual invoice table name in this workspace.
-- 4. Sales revenue control total for FY2025 should reconcile to R480,000,023.35.
-- 5. Some promotion costs overlap FY2025 but are not prorated by date.
--    Do not describe the full promotion cost as an exact FY2025 expense.
-- 6. GL COGS account 5000 does not reconcile to sales-line COGS. Investigate
--    before using GL COGS as a direct substitute for sales-line COGS.

-- ============================================================
-- PHASE 1: DATA PROFILING, KEYS, RELATIONSHIPS AND SCOPE
-- ============================================================

-- 1.1 Row counts for the main tables used in the analysis
SELECT 'sizwe_sales_orders' AS table_name, COUNT(*) AS row_count
FROM workspace.default.sizwe_sales_orders
UNION ALL
SELECT 'sizwe_sales_lines', COUNT(*) FROM workspace.default.sizwe_sales_lines
UNION ALL
SELECT 'products', COUNT(*) FROM workspace.default.products
UNION ALL
SELECT 'customers', COUNT(*) FROM workspace.default.customers
UNION ALL
SELECT 'reps', COUNT(*) FROM workspace.default.reps
UNION ALL
SELECT 'ar_ledger', COUNT(*) FROM workspace.default.ar_ledger
UNION ALL
SELECT 'listing_fees', COUNT(*) FROM workspace.default.listing_fees
UNION ALL
SELECT 'trade_promotions', COUNT(*) FROM workspace.default.trade_promotions
UNION ALL
SELECT 'stock_on_hand', COUNT(*) FROM workspace.default.stock_on_hand
UNION ALL
SELECT 'purchase_orders', COUNT(*) FROM workspace.default.purchase_orders
UNION ALL
SELECT 'p_invoices', COUNT(*) FROM workspace.default.p_invoices
UNION ALL
SELECT 'ap_payments', COUNT(*) FROM workspace.default.ap_payments
UNION ALL
SELECT 'vendors', COUNT(*) FROM workspace.default.vendors
UNION ALL
SELECT 'gl_transactions', COUNT(*) FROM workspace.default.gl_transactions;

-- 1.2 Sales order date range and status profile
SELECT
    MIN(order_date) AS first_order_date,
    MAX(order_date) AS last_order_date,
    COUNT(*) AS total_orders,
    COUNT_IF(order_date IS NULL) AS missing_order_dates,
    COUNT_IF(delivery_date IS NULL) AS missing_delivery_dates
FROM workspace.default.sizwe_sales_orders;

SELECT status, COUNT(*) AS order_count
FROM workspace.default.sizwe_sales_orders
GROUP BY status
ORDER BY order_count DESC;

-- 1.3 Duplicate primary/composite key checks
-- Expected result from completed profiling: no rows returned for duplicates.
SELECT order_id, COUNT(*) AS duplicate_count
FROM workspace.default.sizwe_sales_orders
GROUP BY order_id
HAVING COUNT(*) > 1;

SELECT sku, COUNT(*) AS duplicate_count
FROM workspace.default.products
GROUP BY sku
HAVING COUNT(*) > 1;

SELECT order_id, line_no, COUNT(*) AS duplicate_count
FROM workspace.default.sizwe_sales_lines
GROUP BY order_id, line_no
HAVING COUNT(*) > 1;

SELECT customer_id, COUNT(*) AS duplicate_count
FROM workspace.default.customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

SELECT rep_id, COUNT(*) AS duplicate_count
FROM workspace.default.reps
GROUP BY rep_id
HAVING COUNT(*) > 1;

-- 1.4 Missing key checks
SELECT
    COUNT(*) AS sales_line_rows,
    COUNT_IF(order_id IS NULL) AS missing_order_id,
    COUNT_IF(line_no IS NULL) AS missing_line_no,
    COUNT_IF(sku IS NULL) AS missing_sku
FROM workspace.default.sizwe_sales_lines;

SELECT
    COUNT(*) AS customer_rows,
    COUNT_IF(customer_id IS NULL) AS missing_customer_id
FROM workspace.default.customers;

SELECT
    COUNT(*) AS rep_rows,
    COUNT_IF(rep_id IS NULL) AS missing_rep_id
FROM workspace.default.reps;

SELECT
    COUNT(*) AS product_rows,
    COUNT_IF(sku IS NULL) AS missing_sku
FROM workspace.default.products;

SELECT
    COUNT(*) AS order_rows,
    COUNT_IF(order_id IS NULL) AS missing_order_id,
    COUNT_IF(order_date IS NULL) AS missing_order_date,
    COUNT_IF(delivery_date IS NULL) AS missing_delivery_date
FROM workspace.default.sizwe_sales_orders;

-- 1.5 Referential integrity / unmatched join checks
-- Expected result: zero unmatched rows for each relationship.
SELECT COUNT(*) AS sales_lines_without_orders
FROM workspace.default.sizwe_sales_lines l
LEFT ANTI JOIN workspace.default.sizwe_sales_orders o
    ON l.order_id = o.order_id;

SELECT COUNT(*) AS sales_lines_without_products
FROM workspace.default.sizwe_sales_lines l
LEFT ANTI JOIN workspace.default.products p
    ON l.sku = p.sku;

SELECT COUNT(*) AS orders_without_customers
FROM workspace.default.sizwe_sales_orders o
LEFT ANTI JOIN workspace.default.customers c
    ON o.customer_id = c.customer_id;

SELECT COUNT(*) AS orders_without_reps
FROM workspace.default.sizwe_sales_orders o
LEFT ANTI JOIN workspace.default.reps r
    ON o.rep_id = r.rep_id;

-- ============================================================
-- PHASE 2: REVENUE, GROSS PROFIT, PRODUCT MIX AND DISCOUNTING
-- ============================================================

-- 2.1 FY2025 revenue control total
-- Expected revenue: approximately R480,000,023.35.
SELECT
    COUNT(*) AS sales_lines,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.cogs), 2) AS cogs,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01';

-- 2.2 FY2024 and FY2025 overall comparison
SELECT
    CASE
        WHEN o.order_date >= DATE '2023-07-01'
         AND o.order_date < DATE '2024-07-01' THEN 'FY2024'
        WHEN o.order_date >= DATE '2024-07-01'
         AND o.order_date < DATE '2025-07-01' THEN 'FY2025'
    END AS financial_year,
    COUNT(*) AS sales_lines,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.cogs), 2) AS cogs,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
WHERE o.order_date >= DATE '2023-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY
    CASE
        WHEN o.order_date >= DATE '2023-07-01'
         AND o.order_date < DATE '2024-07-01' THEN 'FY2024'
        WHEN o.order_date >= DATE '2024-07-01'
         AND o.order_date < DATE '2025-07-01' THEN 'FY2025'
    END
ORDER BY financial_year;

-- 2.3 FY2025 profitability by product line
SELECT
    p.product_line,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.cogs), 2) AS cogs,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
JOIN workspace.default.products p
    ON l.sku = p.sku
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY p.product_line
ORDER BY revenue DESC;

-- 2.4 Product-line revenue share and margin by financial year
SELECT
    CASE
        WHEN o.order_date < DATE '2024-07-01' THEN 'FY2024'
        ELSE 'FY2025'
    END AS financial_year,
    p.product_line,
    SUM(l.line_revenue) AS revenue,
    SUM(l.line_revenue - l.cogs) AS gross_profit,
    SUM(l.line_revenue) /
        SUM(SUM(l.line_revenue)) OVER (
            PARTITION BY CASE
                WHEN o.order_date < DATE '2024-07-01' THEN 'FY2024'
                ELSE 'FY2025'
            END
        ) * 100 AS revenue_share_pct,
    SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100
        AS gross_margin_pct
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
JOIN workspace.default.products p
    ON l.sku = p.sku
WHERE o.order_date >= DATE '2023-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY
    CASE
        WHEN o.order_date < DATE '2024-07-01' THEN 'FY2024'
        ELSE 'FY2025'
    END,
    p.product_line
ORDER BY financial_year, revenue DESC;

-- 2.5 Revenue-weighted discount rate by financial year
-- Weighted discount = SUM(discount rate x pre-discount line value)
-- divided by SUM(pre-discount line value). This is an analytical estimate
-- based on the available line_revenue and discount_pct fields.
SELECT
    CASE
        WHEN o.order_date < DATE '2024-07-01' THEN 'FY2024'
        ELSE 'FY2025'
    END AS financial_year,
    ROUND(
        SUM(l.line_revenue * l.discount_pct) /
        NULLIF(SUM(l.line_revenue), 0) * 100, 2
    ) AS weighted_discount_pct,
    ROUND(AVG(l.discount_pct) * 100, 2) AS average_discount_pct,
    COUNT_IF(l.discount_pct > 0) AS discounted_lines,
    COUNT(*) AS total_lines
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
WHERE o.order_date >= DATE '2023-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY
    CASE
        WHEN o.order_date < DATE '2024-07-01' THEN 'FY2024'
        ELSE 'FY2025'
    END
ORDER BY financial_year;

-- 2.6 Overall channel profitability in FY2025
SELECT
    o.channel,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.cogs), 2) AS cogs,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY o.channel
ORDER BY revenue DESC;

-- 2.7 Channel and product-line profitability in FY2025
SELECT
    o.channel,
    p.product_line,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct
FROM workspace.default.sizwe_sales_orders o
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
JOIN workspace.default.products p
    ON l.sku = p.sku
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY o.channel, p.product_line
ORDER BY o.channel, revenue DESC;

-- ============================================================
-- PHASE 3: RECEIVABLES, COLLECTIONS AND SELLING COSTS
-- ============================================================

-- 3.1 Full AR ledger profile (not FY2025-only)
SELECT
    COUNT(*) AS invoice_count,
    COUNT(DISTINCT invoice_no) AS unique_invoice_numbers,
    MIN(invoice_date) AS first_invoice_date,
    MAX(invoice_date) AS last_invoice_date,
    ROUND(SUM(invoice_amount), 2) AS total_invoiced,
    ROUND(SUM(amount_settled), 2) AS total_settled,
    ROUND(SUM(invoice_amount - amount_settled), 2) AS outstanding_balance,
    ROUND(SUM(amount_settled) / SUM(invoice_amount) * 100, 2)
        AS collection_pct
FROM workspace.default.ar_ledger;

-- 3.2 Outstanding and overdue balances as at 30 June 2025
SELECT
    COUNT(*) AS outstanding_invoices,
    ROUND(SUM(invoice_amount - amount_settled), 2) AS total_outstanding,
    ROUND(SUM(
        CASE WHEN due_date < DATE '2025-06-30'
             THEN invoice_amount - amount_settled ELSE 0 END
    ), 2) AS overdue_balance,
    ROUND(SUM(
        CASE WHEN due_date >= DATE '2025-06-30'
             THEN invoice_amount - amount_settled ELSE 0 END
    ), 2) AS not_yet_due_balance
FROM workspace.default.ar_ledger
WHERE invoice_amount > amount_settled;

-- 3.3 Average payment time and lateness for fully settled invoices
SELECT
    ROUND(AVG(DATEDIFF(settlement_date, invoice_date)), 2)
        AS average_days_to_pay,
    ROUND(AVG(
        CASE WHEN settlement_date > due_date
             THEN DATEDIFF(settlement_date, due_date) END
    ), 2) AS average_days_late_when_paid_late
FROM workspace.default.ar_ledger
WHERE amount_settled >= invoice_amount
  AND settlement_date IS NOT NULL;

-- 3.4 Overdue ageing at 30 June 2025
WITH overdue AS (
    SELECT
        invoice_no,
        due_date,
        invoice_amount - amount_settled AS outstanding_amount,
        DATEDIFF(DATE '2025-06-30', due_date) AS days_overdue
    FROM workspace.default.ar_ledger
    WHERE invoice_amount > amount_settled
      AND due_date < DATE '2025-06-30'
)
SELECT
    CASE
        WHEN days_overdue BETWEEN 1 AND 30 THEN '1-30 days'
        WHEN days_overdue BETWEEN 31 AND 60 THEN '31-60 days'
        WHEN days_overdue BETWEEN 61 AND 90 THEN '61-90 days'
        ELSE '>90 days'
    END AS ageing_bucket,
    COUNT(*) AS invoice_count,
    ROUND(SUM(outstanding_amount), 2) AS overdue_amount
FROM overdue
GROUP BY
    CASE
        WHEN days_overdue BETWEEN 1 AND 30 THEN '1-30 days'
        WHEN days_overdue BETWEEN 31 AND 60 THEN '31-60 days'
        WHEN days_overdue BETWEEN 61 AND 90 THEN '61-90 days'
        ELSE '>90 days'
    END
ORDER BY MIN(days_overdue);

-- 3.5 Outstanding and overdue balances by sales channel
SELECT
    c.channel,
    COUNT(DISTINCT a.customer_id) AS customers_with_debt,
    COUNT(*) AS outstanding_invoices,
    ROUND(SUM(a.invoice_amount - a.amount_settled), 2)
        AS outstanding_balance,
    ROUND(SUM(
        CASE WHEN a.due_date < DATE '2025-06-30'
             THEN a.invoice_amount - a.amount_settled ELSE 0 END
    ), 2) AS overdue_balance
FROM workspace.default.ar_ledger a
JOIN workspace.default.customers c
    ON a.customer_id = c.customer_id
WHERE a.invoice_amount > a.amount_settled
GROUP BY c.channel
ORDER BY outstanding_balance DESC;

-- 3.6 Customer credit-limit exposure
WITH customer_debt AS (
    SELECT
        customer_id,
        SUM(invoice_amount - amount_settled) AS outstanding_balance,
        SUM(CASE WHEN due_date < DATE '2025-06-30'
                 THEN invoice_amount - amount_settled ELSE 0 END)
            AS overdue_balance
    FROM workspace.default.ar_ledger
    WHERE invoice_amount > amount_settled
    GROUP BY customer_id
)
SELECT
    c.customer_id,
    c.trading_name,
    c.channel,
    c.segment,
    c.credit_limit,
    d.outstanding_balance,
    d.overdue_balance,
    GREATEST(d.outstanding_balance - c.credit_limit, 0)
        AS amount_above_credit_limit
FROM customer_debt d
JOIN workspace.default.customers c
    ON d.customer_id = c.customer_id
ORDER BY d.outstanding_balance DESC
LIMIT 10;

-- 3.7 Listing fees by product line during FY2025
SELECT
    p.product_line,
    ROUND(SUM(lf.fee), 2) AS listing_fees
FROM workspace.default.listing_fees lf
JOIN workspace.default.products p
    ON lf.sku = p.sku
WHERE lf.period >= DATE '2024-07-01'
  AND lf.period < DATE '2025-07-01'
GROUP BY p.product_line
ORDER BY listing_fees DESC;

-- 3.8 Promotion cost by mechanic for promotions overlapping FY2025.
-- NOTE: full promotion cost is summed; cost is not prorated across dates.
SELECT
    mechanic,
    COUNT(*) AS promotion_count,
    COUNT(DISTINCT customer_id) AS customers,
    ROUND(SUM(cost), 2) AS full_recorded_promotion_cost,
    ROUND(AVG(cost), 2) AS average_cost_per_promotion
FROM workspace.default.trade_promotions
WHERE start_date <= DATE '2025-06-30'
  AND end_date >= DATE '2024-07-01'
GROUP BY mechanic
ORDER BY full_recorded_promotion_cost DESC;

-- 3.9 Combined listing and promotion costs by product line.
-- Separate aggregation prevents many-to-many join duplication.
WITH listing AS (
    SELECT
        p.product_line,
        SUM(lf.fee) AS listing_fees
    FROM workspace.default.listing_fees lf
    JOIN workspace.default.products p ON lf.sku = p.sku
    WHERE lf.period >= DATE '2024-07-01'
      AND lf.period < DATE '2025-07-01'
    GROUP BY p.product_line
),
promotion AS (
    SELECT
        p.product_line,
        SUM(tp.cost) AS promotion_cost
    FROM workspace.default.trade_promotions tp
    JOIN workspace.default.products p ON tp.sku = p.sku
    WHERE tp.start_date <= DATE '2025-06-30'
      AND tp.end_date >= DATE '2024-07-01'
    GROUP BY p.product_line
)
SELECT
    COALESCE(l.product_line, pr.product_line) AS product_line,
    ROUND(COALESCE(l.listing_fees, 0), 2) AS listing_fees,
    ROUND(COALESCE(pr.promotion_cost, 0), 2) AS promotion_cost,
    ROUND(
        COALESCE(l.listing_fees, 0) + COALESCE(pr.promotion_cost, 0), 2
    ) AS combined_selling_costs
FROM listing l
FULL OUTER JOIN promotion pr
    ON l.product_line = pr.product_line
ORDER BY combined_selling_costs DESC;

-- ============================================================
-- PHASE 4: CUSTOMER SEGMENTS, PRODUCTS, INVENTORY AND SUPPLIERS
-- ============================================================

-- 4.1 FY2025 customer segment profitability
SELECT
    c.segment,
    COUNT(DISTINCT c.customer_id) AS total_customers,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.cogs), 2) AS cogs,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct,
    ROUND(
        SUM(l.line_revenue) / COUNT(DISTINCT c.customer_id), 2
    ) AS revenue_per_customer
FROM workspace.default.customers c
JOIN workspace.default.sizwe_sales_orders o
    ON c.customer_id = o.customer_id
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY c.segment
ORDER BY revenue DESC;

-- 4.2 Segment-level outstanding debt and credit-limit exposure
WITH customer_debt AS (
    SELECT
        customer_id,
        SUM(invoice_amount - amount_settled) AS outstanding_balance,
        SUM(CASE WHEN due_date < DATE '2025-06-30'
                 THEN invoice_amount - amount_settled ELSE 0 END)
            AS overdue_balance
    FROM workspace.default.ar_ledger
    WHERE invoice_amount > amount_settled
    GROUP BY customer_id
)
SELECT
    c.segment,
    COUNT(DISTINCT d.customer_id) AS customers_with_debt,
    ROUND(SUM(d.outstanding_balance), 2) AS outstanding_balance,
    ROUND(SUM(d.overdue_balance), 2) AS overdue_balance,
    COUNT(DISTINCT CASE
        WHEN d.outstanding_balance > c.credit_limit THEN c.customer_id
    END) AS customers_over_credit_limit,
    ROUND(SUM(GREATEST(d.outstanding_balance - c.credit_limit, 0)), 2)
        AS amount_above_credit_limits
FROM customer_debt d
JOIN workspace.default.customers c
    ON d.customer_id = c.customer_id
GROUP BY c.segment
ORDER BY outstanding_balance DESC;

-- 4.3 Segment product-line profitability in FY2025
SELECT
    c.segment,
    p.product_line,
    COUNT(DISTINCT o.order_id) AS total_orders,
    SUM(l.units) AS total_units,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit,
    ROUND(
        SUM(l.line_revenue - l.cogs) / SUM(l.line_revenue) * 100, 2
    ) AS gross_margin_pct
FROM workspace.default.customers c
JOIN workspace.default.sizwe_sales_orders o
    ON c.customer_id = o.customer_id
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
JOIN workspace.default.products p
    ON l.sku = p.sku
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01'
GROUP BY c.segment, p.product_line
ORDER BY c.segment, revenue DESC;

-- 4.4 FY2025 House Blend pack-size performance by segment
SELECT
    c.segment,
    p.sku,
    p.product_name,
    SUM(l.units) AS units_sold,
    ROUND(SUM(l.line_revenue), 2) AS revenue,
    ROUND(SUM(l.line_revenue - l.cogs), 2) AS gross_profit
FROM workspace.default.customers c
JOIN workspace.default.sizwe_sales_orders o
    ON c.customer_id = o.customer_id
JOIN workspace.default.sizwe_sales_lines l
    ON o.order_id = l.order_id
JOIN workspace.default.products p
    ON l.sku = p.sku
WHERE o.order_date >= DATE '2024-07-01'
  AND o.order_date < DATE '2025-07-01'
  AND p.product_line = 'House Blend'
  AND c.segment IN ('Independent Cafe', 'Grocery Chain')
GROUP BY c.segment, p.sku, p.product_name
ORDER BY c.segment, p.sku;

-- 4.5 Latest stock-on-hand snapshot by product line
WITH latest_snapshot AS (
    SELECT MAX(snapshot_date) AS snapshot_date
    FROM workspace.default.stock_on_hand
)
SELECT
    p.product_line,
    COUNT(DISTINCT s.sku) AS number_of_products,
    ROUND(SUM(s.quantity), 2) AS total_quantity,
    ROUND(SUM(s.value), 2) AS total_stock_value
FROM workspace.default.stock_on_hand s
JOIN latest_snapshot ls
    ON s.snapshot_date = ls.snapshot_date
JOIN workspace.default.products p
    ON s.sku = p.sku
GROUP BY p.product_line
ORDER BY total_stock_value DESC;

-- 4.6 Estimated inventory turnover and inventory days by product line.
-- Average stock value is calculated from monthly total stock values.
WITH monthly_stock AS (
    SELECT
        DATE_TRUNC('MONTH', s.snapshot_date) AS stock_month,
        p.product_line,
        SUM(s.value) AS monthly_stock_value
    FROM workspace.default.stock_on_hand s
    JOIN workspace.default.products p ON s.sku = p.sku
    WHERE s.snapshot_date >= DATE '2024-07-01'
      AND s.snapshot_date < DATE '2025-07-01'
    GROUP BY DATE_TRUNC('MONTH', s.snapshot_date), p.product_line
),
average_stock AS (
    SELECT
        product_line,
        AVG(monthly_stock_value) AS average_stock_value
    FROM monthly_stock
    GROUP BY product_line
),
annual_cogs AS (
    SELECT
        p.product_line,
        SUM(l.cogs) AS annual_cogs
    FROM workspace.default.sizwe_sales_orders o
    JOIN workspace.default.sizwe_sales_lines l
        ON o.order_id = l.order_id
    JOIN workspace.default.products p
        ON l.sku = p.sku
    WHERE o.order_date >= DATE '2024-07-01'
      AND o.order_date < DATE '2025-07-01'
    GROUP BY p.product_line
)
SELECT
    a.product_line,
    ROUND(a.average_stock_value, 2) AS average_stock_value,
    ROUND(c.annual_cogs, 2) AS annual_cogs,
    ROUND(c.annual_cogs / NULLIF(a.average_stock_value, 0), 2)
        AS inventory_turnover,
    ROUND(
        a.average_stock_value / NULLIF(c.annual_cogs, 0) * 365, 1
    ) AS inventory_days
FROM average_stock a
JOIN annual_cogs c
    ON a.product_line = c.product_line
ORDER BY inventory_days DESC;

-- 4.7 FY2025 supplier delivery performance
SELECT
    COUNT(*) AS purchase_orders,
    COUNT_IF(received_date IS NOT NULL) AS received_orders,
    COUNT_IF(received_date > expected_date) AS late_deliveries,
    COUNT_IF(received_date <= expected_date) AS on_time_deliveries,
    ROUND(AVG(DATEDIFF(received_date, expected_date)), 2)
        AS average_days_difference
FROM workspace.default.purchase_orders
WHERE order_date >= DATE '2024-07-01'
  AND order_date < DATE '2025-07-01'
  AND received_date IS NOT NULL;

-- 4.8 Supplier delivery performance by vendor
SELECT
    v.vendor_name,
    v.vendor_type,
    v.is_foreign,
    COUNT(*) AS purchase_orders,
    COUNT_IF(po.received_date > po.expected_date) AS late_deliveries,
    ROUND(
        COUNT_IF(po.received_date > po.expected_date) /
        COUNT(*) * 100, 2
    ) AS late_delivery_pct,
    ROUND(AVG(DATEDIFF(po.received_date, po.expected_date)), 2)
        AS average_days_difference,
    ROUND(SUM(po.order_value_zar), 2) AS purchase_value_zar
FROM workspace.default.purchase_orders po
JOIN workspace.default.vendors v
    ON po.vendor_id = v.vendor_id
WHERE po.order_date >= DATE '2024-07-01'
  AND po.order_date < DATE '2025-07-01'
  AND po.received_date IS NOT NULL
GROUP BY v.vendor_name, v.vendor_type, v.is_foreign
ORDER BY late_delivery_pct DESC;

-- 4.9 Supplier payment timing.
-- Uses the latest recorded payment date for each vendor/invoice pair.
WITH invoice_payments AS (
    SELECT
        vendor_id,
        invoice_no,
        MAX(payment_date) AS latest_payment_date,
        SUM(amount) AS total_payment_amount
    FROM workspace.default.ap_payments
    GROUP BY vendor_id, invoice_no
)
SELECT
    COUNT(*) AS matched_invoices,
    ROUND(AVG(DATEDIFF(ip.latest_payment_date, i.invoice_date)), 2)
        AS average_days_to_pay,
    ROUND(AVG(DATEDIFF(ip.latest_payment_date, i.due_date)), 2)
        AS average_days_vs_due_date,
    COUNT_IF(ip.latest_payment_date > i.due_date) AS late_payments,
    COUNT_IF(ip.latest_payment_date <= i.due_date) AS on_time_payments
FROM workspace.default.p_invoices i
JOIN invoice_payments ip
    ON i.vendor_id = ip.vendor_id
   AND i.invoice_no = ip.invoice_no
WHERE i.invoice_date >= DATE '2024-07-01'
  AND i.invoice_date < DATE '2025-07-01';

-- ============================================================
-- PHASE 4 SUPPORTING FINANCIAL ANALYSIS: GENERAL LEDGER AND BANK
-- ============================================================

-- 4.10 FY2025 expense balances by chart-of-accounts line
SELECT
    c.account_code,
    c.account_name,
    c.reporting_line,
    ROUND(SUM(g.debit), 2) AS total_debits,
    ROUND(SUM(g.credit), 2) AS total_credits,
    ROUND(SUM(g.debit - g.credit), 2) AS net_amount
FROM workspace.default.gl_transactions g
JOIN workspace.default.chart_of_accounts c
    ON g.account_code = c.account_code
WHERE g.transaction_date >= DATE '2024-07-01'
  AND g.transaction_date < DATE '2025-07-01'
  AND c.account_type = 'Expense'
GROUP BY c.account_code, c.account_name, c.reporting_line
ORDER BY net_amount DESC;

-- 4.11 FY2025 bank account movement by source module
SELECT
    source_module,
    COUNT(*) AS transaction_count,
    ROUND(SUM(debit), 2) AS total_debits,
    ROUND(SUM(credit), 2) AS total_credits,
    ROUND(SUM(debit - credit), 2) AS net_movement
FROM workspace.default.gl_transactions
WHERE transaction_date >= DATE '2024-07-01'
  AND transaction_date < DATE '2025-07-01'
  AND account_code = 1000
GROUP BY source_module
ORDER BY ABS(SUM(debit - credit)) DESC;

-- 4.12 Bank cashbook transaction descriptions
SELECT
    description,
    COUNT(*) AS transaction_count,
    ROUND(SUM(debit), 2) AS total_debits,
    ROUND(SUM(credit), 2) AS total_credits,
    ROUND(SUM(debit - credit), 2) AS net_movement
FROM workspace.default.gl_transactions
WHERE transaction_date >= DATE '2024-07-01'
  AND transaction_date < DATE '2025-07-01'
  AND account_code = 1000
  AND source_module = 'Cashbook'
GROUP BY description
ORDER BY transaction_count DESC;

-- 4.13 Check whether loan and revolving facility accounts have postings
SELECT
    account_code,
    COUNT(*) AS transaction_count,
    ROUND(SUM(debit), 2) AS total_debits,
    ROUND(SUM(credit), 2) AS total_credits
FROM workspace.default.gl_transactions
WHERE account_code IN (2300, 2310)
GROUP BY account_code
ORDER BY account_code;

-- END OF SCRIPT
