# Pulane_Capstone_Project_DE
Capstone project for data engineering

## Business Analytics – Q1 to Q4
## Q1. Monthly revenue and order count trend (2017–2018)

**SQL query**
---sql:
USE olist_dwh;
GO

SELECT
    YEAR(d.full_date) AS order_year,
    MONTH(d.full_date) AS order_month,
    DATENAME(MONTH, d.full_date) AS month_name,
    COUNT(DISTINCT fs.order_id) AS order_count,
    SUM(fs.price) AS monthly_revenue
FROM gold.fact_sales fs
INNER JOIN gold.dim_date d
    ON fs.order_date_key = d.date_key
WHERE YEAR(d.full_date) IN (2017, 2018)
GROUP BY
    YEAR(d.full_date),
    MONTH(d.full_date),
    DATENAME(MONTH, d.full_date)
ORDER BY
    order_year,
    order_month;

</> Markdown
**Results**
Month	Revenue	Orders
Jan 2017	120,312.87	789
Feb 2017	247,303.02	1,733
Mar 2017	374,344.30	2,641
Apr 2017	359,927.23	2,391
May 2017	506,071.14	3,660
Jun 2017	433,038.60	3,217
Jul 2017	498,031.48	3,969
Aug 2017	573,971.68	4,293
Sep 2017	624,401.69	4,243
Oct 2017	664,219.43	4,568
Nov 2017	1,010,271.37	7,451
Dec 2017	743,914.17	5,624
Jan 2018	950,030.36	7,220
Feb 2018	844,178.71	6,694
Mar 2018	983,213.44	7,188
Apr 2018	996,647.75	6,934
May 2018	996,517.68	6,853
Jun 2018	865,124.31	6,160
Jul 2018	895,507.22	6,273
Aug 2018	854,686.33	6,452
Sep 2018	145.00	1

**Key findings**
- Revenue and order volumes generally increased throughout 2017.
- November 2017 recorded the highest monthly revenue at 1,010,271.37.
- Revenue remained relatively strong during the first eight months of 2018.
- September 2018 contains only one recorded order, worth 145.00, indicating that the month is incomplete in the available results.
- 
**Business interpretation**

The business experienced substantial growth in revenue and order volumes during 2017, followed by consistently high activity during the first eight months of 2018. November 2017 was the strongest month analysed.

## Q2. Top 10 product categories by revenue
**SQL query**
USE olist_dwh;
GO

SELECT TOP (10)
    COALESCE(dp.category_name_en, 'Unknown') AS product_category,
    SUM(fs.price) AS total_revenue,
    COUNT(DISTINCT fs.order_id) AS order_count,
    COUNT(*) AS items_sold
FROM gold.fact_sales fs
INNER JOIN gold.dim_product dp
    ON fs.product_key = dp.product_key
GROUP BY
    COALESCE(dp.category_name_en, 'Unknown')
ORDER BY
    total_revenue DESC;


**Results**
Product category	Revenue	Orders	Items sold
health_beauty	1,258,681.34	8,836	9,670
watches_gifts	1,205,005.68	5,624	5,991
bed_bath_table	1,036,988.68	9,417	11,115
sports_leisure	988,048.97	7,720	8,641
computers_accessories	911,954.32	6,689	7,827
furniture_decor	729,762.49	6,449	8,334
cool_stuff	635,290.85	3,632	3,796
housewares	632,248.66	5,884	6,964
auto	592,720.11	3,897	4,235
garden_tools	485,256.46	3,518	4,347

**Key findings**
- Health and beauty generated the highest revenue at 1,258,681.34.
- Watches and gifts ranked second at 1,205,005.68.
- Bed, bath and table recorded the highest order count and items sold among the top 10 categories.
- Garden tools ranked tenth at 485,256.46.
  
**Business interpretation**

Health and beauty and watches and gifts are the leading revenue-generating categories. Bed, bath and table also demonstrates strong demand, recording the highest number of orders and items sold among the top categories.

## Q3. Top 10 sellers by revenue and their average review scores
**SQL query**
USE olist_dwh;
GO

WITH seller_orders AS
(
    SELECT DISTINCT
        fs.order_id,
        fs.seller_key
    FROM gold.fact_sales fs
    WHERE fs.seller_key <> -1
),
seller_revenue AS
(
    SELECT
        fs.seller_key,
        SUM(fs.price) AS total_revenue
    FROM gold.fact_sales fs
    WHERE fs.seller_key <> -1
    GROUP BY
        fs.seller_key
),
seller_reviews AS
(
    SELECT
        so.seller_key,
        AVG(CAST(fr.review_score AS DECIMAL(10,2))) AS avg_review_score
    FROM seller_orders so
    INNER JOIN gold.fact_reviews fr
        ON so.order_id = fr.order_id
    GROUP BY
        so.seller_key
)
SELECT TOP (10)
    ds.seller_id,
    sr.total_revenue,
    svr.avg_review_score
FROM seller_revenue sr
INNER JOIN seller_reviews svr
    ON sr.seller_key = svr.seller_key
INNER JOIN gold.dim_seller ds
    ON sr.seller_key = ds.seller_key
ORDER BY
    sr.total_revenue DESC;


**Results**
Seller ID	Revenue	Average review score
4869f7a5dfa277a7dca6462dcf3b52b2	229,472.63	4.13
53243585a1d6dc2643021fd1853d8905	222,776.05	4.13
4a3ca9315b744ce9f8e9374361493884	200,472.92	3.83
fa1c13f2614d7b5c4749cbc52fecda94	194,042.03	4.34
7c67e1448b00f6e969d365cea6b010ab	187,923.89	3.49
7e93a43ef30c4f03f38b393420bc753a	176,431.87	4.21
da8622b14eb17ae2831f4ac5b9dab84a	160,236.57	4.18
7a67c85e85bb2ce8582c35f2203ad736	141,745.53	4.24
1025f0e2d44d7041d6cf58b6550e0bfa	138,968.55	4.00
955fee9216a65b617aa5c0531780ce60	135,171.70	4.16

**Key findings**
- The highest-revenue seller generated 229,472.63.
- All 10 sellers achieved average review scores above 3.4.
- Seller fa1c13f2614d7b5c4749cbc52fecda94 achieved the highest average review score at approximately 4.34.
- Seller 7c67e1448b00f6e969d365cea6b010ab recorded the lowest average score among the top 10 at approximately 3.49.
Business interpretation

High revenue does not automatically correspond to the highest customer satisfaction. Seller performance should therefore be evaluated using both revenue and customer review scores.

## Q4. Percentage of orders delivered late, by customer state
**SQL query**
USE olist_dwh;
GO

WITH order_delivery AS
(
    SELECT DISTINCT
        fs.order_id,
        dc.customer_state,
        fs.is_late
    FROM gold.fact_sales fs
    INNER JOIN gold.dim_customer dc
        ON fs.customer_key = dc.customer_key
    WHERE
        fs.is_late IS NOT NULL
        AND fs.customer_key <> -1
)
SELECT
    customer_state,
    COUNT(*) AS delivered_orders,
    SUM(CASE WHEN is_late = 1 THEN 1 ELSE 0 END) AS late_orders,
    CAST(
        100.0 * SUM(CASE WHEN is_late = 1 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(*), 0)
        AS DECIMAL(10,2)
    ) AS late_delivery_percentage
FROM order_delivery
GROUP BY
    customer_state
ORDER BY
    late_delivery_percentage DESC;


**Results**
State	Delivered orders	Late orders	Late delivery %
AL	397	95	23.93%
MA	717	141	19.67%
PI	476	76	15.97%
CE	1,279	196	15.32%
SE	336	51	15.18%
BA	3,256	457	14.04%
RJ	12,352	1,664	13.47%
TO	274	35	12.77%
PA	946	117	12.37%
ES	1,995	244	12.23%
RR	41	5	12.20%
MS	701	81	11.55%
PB	517	57	11.03%
PE	1,594	172	10.79%
RN	474	51	10.76%
SC	3,548	346	9.75%
GO	1,957	160	8.18%
RS	5,343	382	7.15%
DF	2,080	147	7.07%
MT	886	60	6.77%
SP	40,496	2,387	5.89%
MG	11,353	638	5.62%
PR	4,923	246	5.00%
AP	67	3	4.48%
AM	145	6	4.14%
AC	80	3	3.75%
RO	243	7	2.88%

**Key findings**
- Alagoas (AL) recorded the highest late-delivery percentage at 23.93%.
- Maranhão (MA) followed at 19.67%.
- Rondônia (RO) recorded the lowest late-delivery percentage at 2.88%.
- São Paulo (SP) had the highest number of late orders at 2,387, but its late-delivery rate was 5.89%.
  
**Business interpretation**

Late-delivery performance varies considerably by customer state. Some states have high late-delivery percentages despite relatively low order volumes. Delivery performance should therefore be monitored by geographic region rather than relying only on total late-order counts.

## Business Analytics – Questions 5–8
## Q5. What is the average delivery time by seller state to customer state? (Top 10 routes)
**SQL query**
USE olist_dwh;
GO

WITH order_routes AS
(
    SELECT DISTINCT
        fs.order_id,
        ds.seller_state,
        dc.customer_state,
        fs.days_to_deliver
    FROM gold.fact_sales fs
    INNER JOIN gold.dim_seller ds
        ON fs.seller_key = ds.seller_key
    INNER JOIN gold.dim_customer dc
        ON fs.customer_key = dc.customer_key
    WHERE
        fs.days_to_deliver IS NOT NULL
        AND fs.seller_key <> -1
        AND fs.customer_key <> -1
)
SELECT TOP (10)
    seller_state,
    customer_state,
    COUNT(*) AS order_count,
    CAST(AVG(CAST(days_to_deliver AS DECIMAL(10,2)))
        AS DECIMAL(10,2)) AS avg_delivery_days
FROM order_routes
GROUP BY
    seller_state,
    customer_state
ORDER BY
    avg_delivery_days DESC;
    
**Results**
Seller state	Customer state	Orders	Average delivery days
CE	AM	1	139.00
AM	AL	1	91.00
BA	AC	1	67.00
ES	PA	3	36.67
RO	SE	1	36.00
BA	AM	1	33.00
GO	AM	2	32.00
SP	RR	33	31.58
MS	BA	3	31.33
PB	AL	1	31.00

**Key findings**
- The Ceará-to-Amazonas route recorded the highest average delivery time at 139 days.
- The Amazonas-to-Alagoas route followed at 91 days.
- São Paulo to Roraima recorded 33 orders and an average delivery time of 31.58 days.
- Several routes have very low order volumes, so their averages should be interpreted carefully.

**Business interpretation**

Delivery times vary significantly between seller and customer states. Long-distance routes may present logistical challenges. The business should investigate routes with consistently high delivery times and consider improvements to transportation and distribution.


## Q6. What is the payment type mix by revenue and average installments?
**SQL query**
USE olist_dwh;
GO

SELECT
    dpt.payment_type,
    COUNT(*) AS payment_records,
    SUM(fp.payment_value) AS total_revenue,
    CAST(AVG(CAST(fp.payment_installments AS DECIMAL(10,2)))
        AS DECIMAL(10,2)) AS avg_installments,
    CAST(
        100.0 * SUM(fp.payment_value)
        / NULLIF(SUM(SUM(fp.payment_value)) OVER (), 0)
        AS DECIMAL(10,2)
    ) AS revenue_percentage
FROM gold.fact_payments fp
INNER JOIN gold.dim_payment_type dpt
    ON fp.payment_type_key = dpt.payment_type_key
GROUP BY
    dpt.payment_type
ORDER BY
    total_revenue DESC;
    
**Results**
Payment type	Payment records	Revenue	Average installments	Revenue share
credit_card	76,795	12,542,084.19	3.51	78.34%
boleto	19,784	2,869,361.27	1.00	17.92%
voucher	5,775	379,436.87	1.00	2.37%
debit_card	1,529	217,989.79	1.00	1.36%
not_defined	3	0.00	1.00	0.00%

**Key findings**
- Credit cards contributed the largest share of revenue at 78.34%.
- Boleto was the second-largest payment method, contributing 17.92%.
- Credit card payments averaged 3.51 installments.
- Boleto, voucher and debit card payments averaged one installment.
  
**Business interpretation**

Credit cards are the dominant payment method, accounting for most of the revenue generated. The average installment figure also indicates that credit card purchases are more frequently spread across multiple payments than other payment types.

## Q7. What percentage of customers are repeat customers?
**SQL query**

--This analysis uses customer_unique_id to identify individual customers rather than customer_id, which can differ across orders.

USE olist_dwh;
GO

WITH customer_orders AS
(
    SELECT
        dc.customer_unique_id,
        COUNT(DISTINCT fs.order_id) AS total_orders
    FROM gold.fact_sales fs
    INNER JOIN gold.dim_customer dc
        ON fs.customer_key = dc.customer_key
    WHERE
        fs.customer_key <> -1
        AND dc.customer_unique_id IS NOT NULL
    GROUP BY
        dc.customer_unique_id
)
SELECT
    COUNT(*) AS total_unique_customers,
    SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END)
        AS repeat_customers,
    SUM(CASE WHEN total_orders = 1 THEN 1 ELSE 0 END)
        AS one_time_customers,
    CAST(
        100.0 * SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(*), 0)
        AS DECIMAL(10,2)
    ) AS repeat_customer_percentage
FROM customer_orders;

**Results**

Metric	Result
Total unique customers	95,420
Repeat customers	2,913
One-time customers	92,507
Repeat customer percentage	3.05%

**Key findings**
- The analysis identified 95,420 unique customers.
- Only 2,913 customers placed more than one order.
- Repeat customers represent 3.05% of the customer base.
- The majority of customers, 92,507, placed only one order.
  
**Business interpretation**

The repeat customer rate is relatively low, indicating that most customers made a single purchase during the period analysed. The business could investigate customer retention strategies, loyalty programmes and targeted promotions to encourage repeat purchases.

## Q8. Does late delivery affect customer review scores?
**SQL query**

**The analysis compares average review scores for late and on-time delivered orders. Reviews are aggregated at order level to avoid counting the same order multiple times.**

USE olist_dwh;
GO

WITH order_delivery AS
(
    SELECT DISTINCT
        order_id,
        is_late
    FROM gold.fact_sales
    WHERE is_late IS NOT NULL
),
order_reviews AS
(
    SELECT
        order_id,
        AVG(CAST(review_score AS DECIMAL(10,2)))
            AS avg_review_score
    FROM gold.fact_reviews
    GROUP BY
        order_id
)
SELECT
    CASE
        WHEN od.is_late = 1 THEN 'Late delivery'
        ELSE 'On-time delivery'
    END AS delivery_status,
    COUNT(*) AS reviewed_orders,
    CAST(AVG(orr.avg_review_score) AS DECIMAL(10,2))
        AS avg_review_score
FROM order_delivery od
INNER JOIN order_reviews orr
    ON od.order_id = orr.order_id
GROUP BY
    od.is_late
ORDER BY
    od.is_late;
    
**Results**

Delivery status	Reviewed orders	Average review score
On-time delivery	87,699	4.30
Late delivery	7,616	2.57

**Key findings**
- On-time deliveries received an average review score of 4.30.
- Late deliveries received an average review score of 2.57.
- Late deliveries received scores that were 1.73 points lower than on-time deliveries.
  
**Business interpretation**

The results show a strong relationship between delivery delays and lower customer satisfaction. Orders delivered late received considerably lower average review scores. Improving delivery reliability could therefore contribute to better customer experiences and higher review scores.


## ETL Orchestration and Rerun Testing

The ETL pipeline is orchestrated using SQL Server Integration Services (SSIS), with the following execution sequence:

1. **Bronze Layer:** `00_master.dtsx` executes the nine individual Bronze packages to load the raw CSV data.
2. **Silver Layer:** `10_silver_load.dtsx` executes `04_silver_create_and_load.sql` to clean, standardise and load the Silver tables.
3. **Gold Layer:** `20_gold_load.dtsx` executes the Gold dimension, fact and validation scripts in sequence.

The overall pipeline is controlled by `99_master_pipeline.dtsx`, which executes Bronze, Silver and Gold in the correct order.

### Rerun Test Results

The complete master pipeline was executed twice successfully to verify rerun reliability and prevent duplicate record accumulation.

The second execution retained the expected row counts across all Gold tables.

| Gold Table | Expected Rows | Actual Rows | Status |
|---|---:|---:|---|
| `dim_customer` | 98,481 | 98,481 | PASS |
| `dim_product` | 32,952 | 32,952 | PASS |
| `dim_seller` | 3,096 | 3,096 | PASS |
| `dim_date` | 1,462 | 1,462 | PASS |
| `fact_sales` | 112,650 | 112,650 | PASS |
| `fact_payments` | 103,886 | 103,886 | PASS |
| `fact_reviews` | 98,410 | 98,410 | PASS |

**Result:** All seven Gold dimension and fact tables retained their expected row counts after the second execution. No additional rows accumulated during the rerun test.
