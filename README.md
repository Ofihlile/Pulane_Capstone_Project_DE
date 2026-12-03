# Pulane_Capstone_Project_DE
Capstone project for data engineering

Business Analytics – Q1 to Q4
Q1. Monthly revenue and order count trend (2017–2018)
SQL query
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


Results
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

Key findings
- Revenue and order volumes generally increased throughout 2017.
- November 2017 recorded the highest monthly revenue at 1,010,271.37.
- Revenue remained relatively strong during the first eight months of 2018.
- September 2018 contains only one recorded order, worth 145.00, indicating that the month is incomplete in the available results.
Business interpretation

The business experienced substantial growth in revenue and order volumes during 2017, followed by consistently high activity during the first eight months of 2018. November 2017 was the strongest month analysed.

Q2. Top 10 product categories by revenue
SQL query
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


Results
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

Key findings
- Health and beauty generated the highest revenue at 1,258,681.34.
- Watches and gifts ranked second at 1,205,005.68.
- Bed, bath and table recorded the highest order count and items sold among the top 10 categories.
- Garden tools ranked tenth at 485,256.46.
Business interpretation

Health and beauty and watches and gifts are the leading revenue-generating categories. Bed, bath and table also demonstrates strong demand, recording the highest number of orders and items sold among the top categories.

Q3. Top 10 sellers by revenue and their average review scores
SQL query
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


Results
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

Key findings
- The highest-revenue seller generated 229,472.63.
- All 10 sellers achieved average review scores above 3.4.
- Seller fa1c13f2614d7b5c4749cbc52fecda94 achieved the highest average review score at approximately 4.34.
- Seller 7c67e1448b00f6e969d365cea6b010ab recorded the lowest average score among the top 10 at approximately 3.49.
Business interpretation

High revenue does not automatically correspond to the highest customer satisfaction. Seller performance should therefore be evaluated using both revenue and customer review scores.

Q4. Percentage of orders delivered late, by customer state
SQL query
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


Results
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

Key findings
- Alagoas (AL) recorded the highest late-delivery percentage at 23.93%.
- Maranhão (MA) followed at 19.67%.
- Rondônia (RO) recorded the lowest late-delivery percentage at 2.88%.
- São Paulo (SP) had the highest number of late orders at 2,387, but its late-delivery rate was 5.89%.
Business interpretation

Late-delivery performance varies considerably by customer state. Some states have high late-delivery percentages despite relatively low order volumes. Delivery performance should therefore be monitored by geographic region rather than relying only on total late-order counts.
