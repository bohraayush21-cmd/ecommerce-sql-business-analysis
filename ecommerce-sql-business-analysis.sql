create database ecommerce_company;
use ecommerce_company;
select* from customers_ecommerce;
select* from order_details_ecommerce;
select* from orders_ecommerce;
select* from products_ecommerce;

## CHECK DATATYPE AND CORRECT THAT
desc customers_ecommerce;
desc order_details_ecommerce;
desc products_ecommerce;
desc orders_ecommerce;

###### DATA CLEANING
#### CORRECT THE FORMAT AND CHANGE THE DATA TYPE
update orders_ecommerce
set order_date= str_to_date(order_date,'%y-%m-%d');

alter table orders_ecommerce
modify column order_date  date;

#### REMOVING DUPLICATES
select customer_id,count(*)
from customers_ecommerce
group by customer_id
having count(*)>1;

## Zero duplicates in customers_ecommerce table

select order_id, count(*)
from orders_ecommerce
group by order_id
having count(*)>1;

## Zero duplicates in orders_ecommerce

select product_id,count(*)
from products_ecommerce
group by product_id
having count(*)>1;

## Zero duplicates found in products_ecommerce

select*,count(*)
from order_details_ecommerce
group by order_id,product_id,quantity,price_per_unit
having count(*)>1;

-- Reason:
-- These queries are used to ensure data integrity by checking duplicates using primary keys.
-- A COUNT(*) > 1 result would indicate data duplication, but here all tables show 0 duplicates, confirming clean structural data.
-- This check finds repeated rows in order_details using full column grouping.
-- Even if COUNT(*) > 1 appears, it does not automatically mean duplicate data, as repeated rows can represent valid transactions.
-- Final decision requires business validation, not just pattern matching.

### We validate (orders_ecommerce) total amount by calculating (order_details_ecommerce col)quantity and price_per_unit
with order_calc as (select order_id,sum(quantity*price_per_unit) as calculated_totals
from order_details_ecommerce
group by order_id
)
select o.order_id,o.total_amount,c.calculated_totals,(o.total_amount-c.calculated_totals) as difference
from orders_ecommerce o 
join order_calc c 
on o.order_id=c.order_id
where (o.total_amount-c.calculated_totals)>=1;

-- Reason:
-- This validation confirms that the total_amount in orders_ecommerce matches
-- the aggregated sum of (quantity * price_per_unit) from order_details_ecommerce.
-- Since the difference is 0, it proves that repeated-looking rows are not causing any data inconsistency,
-- and they represent valid transactional data rather than true duplicates.

### Validate price between product_table_price and order_details_price base on product_id
select o.order_id,o.product_id,p.price as product_table_price,o.price_per_unit as order_table_price,
	case 
        when o.price_per_unit = p.price then 'match'
        when o.price_per_unit > p.price then 'order price higher'
        when o.price_per_unit < p.price then 'order price lower'
        else 'check'
    end as price_validation
from order_details_ecommerce o
join products_ecommerce p
on o.product_id = p.product_id
where o.price_per_unit <> p.price;
    
    
###  Check null values
SELECT 
    SUM(CASE WHEN order_id IS NULL THEN 1 ELSE 0 END) AS null_order_id,
    SUM(CASE WHEN product_id IS NULL THEN 1 ELSE 0 END) AS null_product_id,
    SUM(CASE WHEN quantity IS NULL THEN 1 ELSE 0 END) AS null_quantity,
    SUM(CASE WHEN price_per_unit IS NULL THEN 1 ELSE 0 END) AS null_price
FROM order_details_ecommerce;

SELECT 
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS null_order_id,
    SUM(CASE WHEN name IS NULL THEN 1 ELSE 0 END) AS null_product_id,
    SUM(CASE WHEN location IS NULL THEN 1 ELSE 0 END) AS null_quantity
FROM customers_ecommerce;

SELECT 
    SUM(CASE WHEN order_id IS NULL THEN 1 ELSE 0 END) AS null_order_id,
    SUM(CASE WHEN order_date IS NULL THEN 1 ELSE 0 END) AS null_product_id,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS null_quantity,
    SUM(CASE WHEN total_amount IS NULL THEN 1 ELSE 0 END) AS null_price
FROM orders_ecommerce;

SELECT 
    SUM(CASE WHEN product_id IS NULL THEN 1 ELSE 0 END) AS null_order_id,
    SUM(CASE WHEN name IS NULL THEN 1 ELSE 0 END) AS null_product_id,
    SUM(CASE WHEN category IS NULL THEN 1 ELSE 0 END) AS null_quantity,
    SUM(CASE WHEN price IS NULL THEN 1 ELSE 0 END) AS null_price
FROM products_ecommerce;

### No NULL values indicate complete and consistent dataset for analysis.

### Text cleaning and detect incosistency
SELECT category, COUNT(*)
FROM products_ecommerce
GROUP BY category;

SELECT name, COUNT(*)
FROM products_ecommerce
GROUP BY name;

SELECT name, COUNT(*)
FROM customers_ecommerce
GROUP BY name;

SELECT location, COUNT(*)
FROM customers_ecommerce
GROUP BY location;

### No inconsistency / no hidden duplicates found

### Detect outliers
with ranked as(select quantity,percent_rank() over(order by quantity) as pr from order_details_ecommerce),
bounds as(select max(case when pr<=0.25 then quantity end ) as Q1,
max(case when pr<=0.75 then quantity end) as Q3
from ranked),
iqr as(select Q1,Q3,(Q3-Q1) AS IQR,(Q3+1.5*(Q3-Q1)) AS upper_bound,(Q1-1.5*(Q3-Q1)) AS lower_bound from bounds)
select r.* from ranked r 
cross join iqr i 
where r.quantity<i.lower_bound or r.quantity>i.upper_bound;

with ranked as(select price_per_unit,percent_rank() over(order by price_per_unit) as pr from order_details_ecommerce),
bounds as( select max(case when pr<=0.25 then price_per_unit end) as Q1,
max(case when pr<=0.75 then price_per_unit end) as Q3 from ranked),
iqr as( select Q1,Q3,(Q3-Q1) as IQR,(Q3+1.5*(Q3-Q1)) as upper_bound,(Q1-1.5*(Q3-Q1)) as lower_bound from bounds)
select r.* from ranked r
cross join iqr i 
where r.price_per_unit<i.lower_bound or i.upper_bound<r.price_per_unit;

with ranked as(select order_id,total_amount,percent_rank() over(order by total_amount) as pr from orders_ecommerce),
bounds as(select max(case when pr<=0.25 then total_amount end ) as Q1,
max(case when pr<=0.75 then total_amount end ) as Q3 from ranked),
iqr as (select Q1,Q3,(Q3-Q1) as IQR,(Q3+1.5*(Q3-Q1)) as upper_bound,(Q1-1.5*(Q3-Q1)) as lower_bound from bounds)
select r.order_id,r.total_amount
from ranked r
cross join iqr i
where r.total_amount < i.lower_bound 
or r.total_amount > i.upper_bound;

with ranked as(select product_id,price,percent_rank() over(order by price) as pr from products_ecommerce),
bounds as(select max(case when pr<=0.25 then price end) as Q1, max(case when pr<=0.75 then price end) as Q3 from ranked),
iqr as (select Q1,Q3,(Q3-Q1) as IQR,(Q3+1.5*(Q3-Q1)) as upper_bound,(Q1-1.5*(Q3-Q1)) as lower_bound from bounds)
select r.product_id,r.price
from ranked r 
cross join iqr i 
where r.price< i.lower_bound
or r.price>i.upper_bound;

-- Filtering OUTLIERS in total_amount using IQR technique.
-- Only those orders are returned which lie outside the normal statistical range.
-- Purpose: To isolate unusual transactions for further business analysis.

##### ANALYSIS
##### BUSINESS CONTEXT ANALYSIS
##### 1) CUSTOMER INSIGHTS
#### GOAL-- THE AIM IS TO UNDERSTAND CUSTOMER DISTRIBUTION.
#### 1) IDENTIFY TOP 3 HIGH VALUE CUSTOMERS AND ANALYZE WHICH LOCATIONS THEY BELONG TO.
SELECT C.CUSTOMER_ID,C.NAME,C.LOCATION,SUM(O.TOTAL_AMOUNT) AS TOTAL_AMOUNT
FROM customers_ecommerce C
JOIN orders_ecommerce O on
C.CUSTOMER_ID=O.CUSTOMER_ID
GROUP BY C.CUSTOMER_ID,C.LOCATION,C.NAME
ORDER BY TOTAL_AMOUNT DESC
LIMIT 3;

#### 2) DETERMINE THE TOP 3 LOCATIONS WITH THE HIGHEST NUMBER OF CUSTOMERS
SELECT LOCATION,COUNT(DISTINCT CUSTOMER_ID) AS TOTAL_CUSTOMERS
FROM customers_ecommerce
GROUP BY LOCATION
ORDER BY TOTAL_CUSTOMERS DESC
LIMIT 3;

#### 3) CUSTOMER SEGMENTATION WITH THE HELP OF RFM METHOD(RECENCY,FREQUENCY,MONETORY)

WITH RFM_BASE AS (SELECT CUSTOMER_ID,MAX(ORDER_DATE) AS LAST_ORDER_DATE,COUNT(ORDER_ID) AS FREQUENCY,SUM(TOTAL_AMOUNT) AS MONETARY
FROM orders_ecommerce
GROUP BY CUSTOMER_ID
),

RFM_CALC AS (SELECT CUSTOMER_ID,
DATEDIFF((SELECT MAX(ORDER_DATE) FROM orders_ecommerce), LAST_ORDER_DATE) AS RECENCY,
FREQUENCY,MONETARY
    FROM RFM_BASE
),

RFM_SCORE AS (SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,
NTILE(4) OVER(ORDER BY RECENCY ASC) AS R_SCORE,
NTILE(4) OVER(ORDER BY FREQUENCY DESC) AS F_SCORE,
NTILE(4) OVER(ORDER BY MONETARY DESC) AS M_SCORE
FROM RFM_CALC
)
SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,R_SCORE,F_SCORE,M_SCORE,
CASE 
WHEN R_SCORE = 4 AND F_SCORE = 4 AND M_SCORE = 4 THEN 'CHAMPION'
WHEN R_SCORE >= 3 AND F_SCORE >= 3 AND M_SCORE >= 3 THEN 'LOYAL'
WHEN R_SCORE = 1 THEN 'AT RISK'
ELSE 'REGULAR CUSTOMER'
END AS CUSTOMER_SEGMENT
FROM RFM_SCORE;


## SEGMENT_DISTRIBUTION
SELECT CUSTOMER_SEGMENT, COUNT(*) AS TOTAL_CUSTOMERS
from (WITH RFM_BASE AS (SELECT CUSTOMER_ID,MAX(ORDER_DATE) AS LAST_ORDER_DATE,COUNT(ORDER_ID) AS FREQUENCY,SUM(TOTAL_AMOUNT) AS MONETARY
FROM orders_ecommerce
GROUP BY CUSTOMER_ID
),

RFM_CALC AS (SELECT CUSTOMER_ID,
DATEDIFF((SELECT MAX(ORDER_DATE) FROM orders_ecommerce), LAST_ORDER_DATE) AS RECENCY,
FREQUENCY,MONETARY
    FROM RFM_BASE
),

RFM_SCORE AS (SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,
NTILE(4) OVER(ORDER BY RECENCY ASC) AS R_SCORE,
NTILE(4) OVER(ORDER BY FREQUENCY DESC) AS F_SCORE,
NTILE(4) OVER(ORDER BY MONETARY DESC) AS M_SCORE
FROM RFM_CALC
)
SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,R_SCORE,F_SCORE,M_SCORE,
CASE 
WHEN R_SCORE = 4 AND F_SCORE = 4 AND M_SCORE = 4 THEN 'CHAMPION'
WHEN R_SCORE >= 3 AND F_SCORE >= 3 AND M_SCORE >= 3 THEN 'LOYAL'
WHEN R_SCORE = 1 THEN 'AT RISK'
ELSE 'REGULAR CUSTOMER'
END AS CUSTOMER_SEGMENT
FROM RFM_SCORE) T GROUP BY CUSTOMER_SEGMENT;

### Most customers fall into the Regular and At-Risk segments, indicating moderate engagement and a potential risk of churn.
### High-value segments like Loyal and Champions are limited,
### highlighting the need to improve retention and convert regular customers into more valuable segments.

## REVENUE CONTRIBUTION BY SEGMENT
SELECT CUSTOMER_SEGMENT,SUM(MONETARY) AS TOTAL_REVENUE
FROM(WITH RFM_BASE AS (SELECT CUSTOMER_ID,MAX(ORDER_DATE) AS LAST_ORDER_DATE,COUNT(ORDER_ID) AS FREQUENCY,SUM(TOTAL_AMOUNT) AS MONETARY
FROM orders_ecommerce
GROUP BY CUSTOMER_ID
),

RFM_CALC AS (SELECT CUSTOMER_ID,
DATEDIFF((SELECT MAX(ORDER_DATE) FROM orders_ecommerce), LAST_ORDER_DATE) AS RECENCY,
FREQUENCY,MONETARY
    FROM RFM_BASE
),

RFM_SCORE AS (SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,
NTILE(4) OVER(ORDER BY RECENCY ASC) AS R_SCORE,
NTILE(4) OVER(ORDER BY FREQUENCY DESC) AS F_SCORE,
NTILE(4) OVER(ORDER BY MONETARY DESC) AS M_SCORE
FROM RFM_CALC
)
SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,R_SCORE,F_SCORE,M_SCORE,
CASE 
WHEN R_SCORE = 4 AND F_SCORE = 4 AND M_SCORE = 4 THEN 'CHAMPION'
WHEN R_SCORE >= 3 AND F_SCORE >= 3 AND M_SCORE >= 3 THEN 'LOYAL'
WHEN R_SCORE = 1 THEN 'AT RISK'
ELSE 'REGULAR CUSTOMER'
END AS CUSTOMER_SEGMENT
FROM RFM_SCORE) T
GROUP BY CUSTOMER_SEGMENT
ORDER BY TOTAL_REVENUE DESC;

### Most revenue comes from Regular and At-Risk customers, indicating dependence on moderately engaged users.
### This creates churn risk and highlights the need to strengthen high-value customer retention.

## AVG SPEND BY CUSTOMER
SELECT CUSTOMER_SEGMENT, AVG(MONETARY) as AVG_SPEND
FROM (WITH RFM_BASE AS (SELECT CUSTOMER_ID,MAX(ORDER_DATE) AS LAST_ORDER_DATE,COUNT(ORDER_ID) AS FREQUENCY,SUM(TOTAL_AMOUNT) AS MONETARY
FROM orders_ecommerce
GROUP BY CUSTOMER_ID
),

RFM_CALC AS (SELECT CUSTOMER_ID,
DATEDIFF((SELECT MAX(ORDER_DATE) FROM orders_ecommerce), LAST_ORDER_DATE) AS RECENCY,
FREQUENCY,MONETARY
    FROM RFM_BASE
),

RFM_SCORE AS (SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,
NTILE(4) OVER(ORDER BY RECENCY ASC) AS R_SCORE,
NTILE(4) OVER(ORDER BY FREQUENCY DESC) AS F_SCORE,
NTILE(4) OVER(ORDER BY MONETARY DESC) AS M_SCORE
FROM RFM_CALC
)
SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,R_SCORE,F_SCORE,M_SCORE,
CASE 
WHEN R_SCORE = 4 AND F_SCORE = 4 AND M_SCORE = 4 THEN 'CHAMPION'
WHEN R_SCORE >= 3 AND F_SCORE >= 3 AND M_SCORE >= 3 THEN 'LOYAL'
WHEN R_SCORE = 1 THEN 'AT RISK'
ELSE 'REGULAR CUSTOMER'
END AS CUSTOMER_SEGMENT
FROM RFM_SCORE) T 
GROUP BY CUSTOMER_SEGMENT;

### Most revenue comes from Regular and At-Risk customers, indicating dependence on moderately engaged users.
### This creates churn risk and highlights the need to strengthen high-value customer retention.

## RISK ANALYSIS
SELECT* FROM(WITH RFM_BASE AS(SELECT CUSTOMER_ID,MAX(ORDER_DATE) AS LAST_ORDER_DATE,COUNT(ORDER_ID) AS FREQUENCY,SUM(TOTAL_AMOUNT) AS MONETARY
FROM orders_ecommerce
GROUP BY CUSTOMER_ID),
RFM_CALC AS(SELECT CUSTOMER_ID, DATEDIFF((SELECT MAX(ORDER_DATE) FROM orders_ecommerce),LAST_ORDER_DATE) AS RECENCY,FREQUENCY,MONETARY
FROM RFM_BASE),
RFM_SCORE AS (SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,
NTILE(4) OVER(ORDER BY RECENCY ASC) AS R_SCORE,
NTILE(4) OVER(ORDER BY FREQUENCY DESC) AS F_SCORE,
NTILE(4) OVER(ORDER BY MONETARY DESC) AS M_SCORE
FROM RFM_CALC)
SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,R_SCORE,F_SCORE,M_SCORE,
CASE WHEN R_SCORE=4 AND F_SCORE=4 AND M_SCORE=4 THEN "CHAMPION"
WHEN R_SCORE>=3 AND F_SCORE>=3 AND M_SCORE>=3 THEN "LOYAL_CUSTOMER"
WHEN R_SCORE=1 THEN "AT RISK" ELSE "REGULAR CUSTOMER" END AS CUSTOMER_SEGMENT
FROM RFM_SCORE) T
WHERE CUSTOMER_SEGMENT="AT RISK" AND MONETARY>(SELECT AVG(MONETARY)
FROM(WITH RFM_BASE AS(SELECT CUSTOMER_ID,MAX(ORDER_DATE) AS LAST_ORDER_DATE,COUNT(ORDER_ID) AS FREQUENCY,SUM(TOTAL_AMOUNT) AS MONETARY
FROM orders_ecommerce
GROUP BY CUSTOMER_ID),
RFM_CALC AS(SELECT CUSTOMER_ID, DATEDIFF((SELECT MAX(ORDER_DATE) FROM orders_ecommerce),LAST_ORDER_DATE) AS RECENCY,FREQUENCY,MONETARY
FROM RFM_BASE),
RFM_SCORE AS (SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,
NTILE(4) OVER(ORDER BY RECENCY ASC) AS R_SCORE,
NTILE(4) OVER(ORDER BY FREQUENCY DESC) AS F_SCORE,
NTILE(4) OVER(ORDER BY MONETARY DESC) AS M_SCORE
FROM RFM_CALC)
SELECT CUSTOMER_ID,RECENCY,FREQUENCY,MONETARY,R_SCORE,F_SCORE,M_SCORE,
CASE WHEN R_SCORE=4 AND F_SCORE=4 AND M_SCORE=4 THEN "CHAMPION"
WHEN R_SCORE>=3 AND F_SCORE>=3 AND M_SCORE>=3 THEN "LOYAL_CUSTOMER"
WHEN R_SCORE=1 THEN 'AT RISK'
ELSE 'REGULAR CUSTOMER'
END AS CUSTOMER_SEGMENT
FROM RFM_SCORE) X );

### A significant number of high-spending customers fall into the At-Risk segment, indicating potential revenue loss.
### Immediate re-engagement strategies are required to prevent churn and retain valuable customers.

#### 4) PARETO ANALYSIS--- ANALYZE WHETHER REVENUE IS CONCENTRATED AMONG A SMALL GROUP OF CUSTOMERS
WITH CUSTOMER_REVENUE AS(SELECT CUSTOMER_ID,SUM(TOTAL_AMOUNT) AS REVENUE
FROM orders_ecommerce
GROUP BY CUSTOMER_ID),
RANKED AS(SELECT CUSTOMER_ID,REVENUE,SUM(REVENUE) OVER(ORDER BY REVENUE DESC) AS CUMULATIVE_REVENUE,
SUM(REVENUE) OVER() AS TOTAL_REVENUE,COUNT(*) OVER() AS TOTAL_CUSTOMERS,
ROW_NUMBER() OVER(ORDER BY REVENUE DESC) AS RN
FROM CUSTOMER_REVENUE)
SELECT COUNT(*) AS CUSTOMERS_FOR_80_PERCENT,
MAX(TOTAL_CUSTOMERS) AS TOTAL_CUSTOMERS,
(COUNT(*)*100.0/MAX(TOTAL_CUSTOMERS)) AS CUSTOMER_PERCENTAGE
FROM RANKED
WHERE CUMULATIVE_REVENUE<=0.8*TOTAL_REVENUE;

-- Pareto Analysis Insight:
-- Around 48.80% of customers contribute to 80% of total revenue.
-- This indicates a relatively balanced revenue distribution rather than a strong 80/20 concentration.
-- Business is not heavily dependent on a small group of customers, suggesting lower risk but also an opportunity
-- to identify and develop high-value (VIP) customers for better profitability.

#### 2) Product Analysis
#### ---Goal is to evaluate Product and category performance

### 1) Identify which product category generate the highest revenue
SELECT P.CATEGORY,SUM(O.QUANTITY*O.PRICE_PER_UNIT) AS REVENUE
FROM products_ecommerce P
LEFT JOIN order_details_ecommerce O
ON P.PRODUCT_ID=O.PRODUCT_ID
GROUP BY P.CATEGORY
ORDER BY REVENUE DESC 
LIMIT 1;

##ELECTRONICS CATEGORY HAS THE HIGHEST REVENUE

### 2) DETERMINE THE TOP SELLING PRODUCTS BASED ON QUANTITY AND REVENUE
SELECT P.PRODUCT_ID,P.NAME,SUM(O.QUANTITY) AS TOTAL_QUANTITY,SUM(O.QUANTITY*O.PRICE_PER_UNIT) AS REVENUE
FROM products_ecommerce P
LEFT JOIN order_details_ecommerce O ON
P.PRODUCT_ID=O.PRODUCT_ID
GROUP BY P.PRODUCT_ID,P.NAME
ORDER BY TOTAL_QUANTITY DESC,REVENUE DESC
LIMIT 1;

## DIGITAL SLR CAMERA HAS HIGHEST SOLD IN QUANTITY AND HIGHEST REVENUE GENERATOR AS WELL

### 3) LOCATION-WISE LOWEST PERFORMING PRODUCT ANALYSIS
WITH PRODUCT_PREF AS(SELECT C.LOCATION,P.PRODUCT_ID,P.NAME,
SUM(OD.QUANTITY) AS TOTAL_QUANTITY,SUM(OD.QUANTITY*OD.PRICE_PER_UNIT) AS TOTAL_REVENUE
FROM customers_ecommerce C
JOIN orders_ecommerce O ON C.CUSTOMER_ID=O.CUSTOMER_ID
JOIN order_details_ecommerce OD ON O.ORDER_ID=OD.ORDER_ID
JOIN products_ecommerce P ON P.PRODUCT_ID=OD.PRODUCT_ID
GROUP BY C.LOCATION,P.PRODUCT_ID,P.NAME),
RANKED AS(SELECT*,DENSE_RANK() OVER(PARTITION BY LOCATION ORDER BY TOTAL_REVENUE ASC) AS RN
FROM PRODUCT_PREF)
SELECT LOCATION,PRODUCT_ID,NAME,TOTAL_QUANTITY,TOTAL_REVENUE
FROM RANKED
WHERE RN=1;
/* 
KEY INSIGHTS & ACTIONS:

1. PRODUCT GAP: Product 8 (Earbuds) is the bottom performer in 70% of locations. 
   Recommendation: Review pricing or replace with higher-demand models.

2. TARGET CITIES: Bangalore & Mumbai show alarmingly low revenue (=<10k). 
   Recommendation: Run localized promotional campaigns to boost visibility.

3. STOCK OPTIMIZATION: Chennai’s "lowest" revenue is 8x higher than Bangalore’s. 
   Recommendation: Shift slow-moving inventory to high-demand hubs like Chennai.

4. MARGIN PRIORITY: Smartwatches in Lucknow generate equal revenue with 40% less volume. 
   Recommendation: Prioritize high-margin items in low-performing regions.
*/


### 4) ANALYZE WHICH PRODUCTS HAVE THE FASTEST PRODUCT TURNOVER RATE
SELECT P.PRODUCT_ID,P.NAME,SUM(OD.QUANTITY) AS TOTAL_QUANTITY,
COUNT(DISTINCT O.ORDER_DATE) AS ACTIVE_DAYS,
SUM(OD.QUANTITY)/COUNT(DISTINCT O.ORDER_DATE) AS TURNOVER_RATE  -- Measures sales velocity: how quickly a product is sold over time (higher = faster demand)
FROM products_ecommerce P
JOIN order_details_ecommerce OD ON OD.PRODUCT_ID=P.PRODUCT_ID
JOIN orders_ecommerce O ON O.ORDER_ID=OD.ORDER_ID
GROUP BY P.PRODUCT_ID,P.NAME
ORDER BY TURNOVER_RATE DESC
LIMIT 1;

-- PORTABLE BLUETOOTH SPEAKER WHICH HAS HIGHEST TURNOVER_RATE WHICH IS 2.8511
-- Identifies top products contributing to 80% of total revenue using cumulative analysis (Pareto principle)
WITH PRODUCT_REVENUE AS(SELECT P.PRODUCT_ID,P.NAME,SUM(OD.QUANTITY*OD.PRICE_PER_UNIT) AS REVENUE
FROM products_ecommerce P 
JOIN order_details_ecommerce OD
ON OD.PRODUCT_ID=P.PRODUCT_ID
GROUP BY P.PRODUCT_ID,P.NAME),
CALC AS(SELECT*,SUM(REVENUE) OVER(ORDER BY REVENUE DESC) AS CUMULATIVE_REVENUE,
SUM(REVENUE) OVER() AS TOTAL_REVENUE
FROM PRODUCT_REVENUE)
SELECT PRODUCT_ID,NAME,REVENUE,ROUND((REVENUE/TOTAL_REVENUE)*100,2) AS CONTRIBUTION_PCT,
ROUND((CUMULATIVE_REVENUE/TOTAL_REVENUE)*100,2) AS CUMULATIVE_PCT
FROM CALC
WHERE CUMULATIVE_REVENUE<=0.8*TOTAL_REVENUE
ORDER BY REVENUE DESC;

-- The analysis shows that approximately 77% of total revenue is generated by the top 3 products,
-- indicating a strong concentration and dependency on a limited number of products.

#### 3) Sales Optimization
#### ---Goal is to analyze sales trends and Growth patterns

### 1) CALCULATE MOM PERCENTAGE CHANGE IN SALES
WITH MOM AS(SELECT DATE_FORMAT(ORDER_DATE,"%Y-%m") AS MONTH_YEAR,SUM(TOTAL_AMOUNT) AS CURRENT_MONTH_AMOUNT
FROM orders_ecommerce
GROUP BY DATE_FORMAT(ORDER_DATE,"%Y-%m"))
SELECT * ,LAG(CURRENT_MONTH_AMOUNT) OVER(ORDER BY MONTH_YEAR) AS PREVIOUS_MONTH_AMOUNT,
((CURRENT_MONTH_AMOUNT-LAG(CURRENT_MONTH_AMOUNT) OVER(ORDER BY MONTH_YEAR))/LAG(CURRENT_MONTH_AMOUNT) OVER(ORDER BY MONTH_YEAR))*100
AS MOM_PERCENTAGE_CHANGE
FROM MOM;

/* 
SALES OPTIMIZATION INSIGHTS:

1. SEASONAL SURGES: July and December show peak growth (+140%).
   Action: Stock up inventory and maximize ad spend 30 days prior to these peaks.

2. VOLATILITY ALERT: Drastic drops follow every peak (e.g., -74% in Feb '24).
   Action: Launch "Retention Campaigns" in slow months to stabilize cash flow.

3. REVENUE STRESS: Growth is event-driven, not consistent.
   Action: Introduce subscription models or off-season discounts to reduce dependency on sale events.
*/
/* 
GROWTH ASSESSMENT (Single Year):

1. OVERALL TREND: Business is in a GROWTH phase, with Dec '23 reaching 
   an all-time high of 27.7L.

2. RUNNING REVENUE: The cumulative sales curve is upward-sloping, 
   indicating healthy market penetration over the year.

3. CURRENT STATUS: We are seeing a 'Seasonal Dip' in Feb '24. 
   Recommendation: Compare this with 'New Customer Acquisition' to see 
   if we are still attracting new users despite low sales volume.
*/

### 2) AOV Trend for Sales Optimization
SELECT DATE_FORMAT(ORDER_DATE, '%Y-%m') AS Month,
SUM(TOTAL_AMOUNT) AS Total_Revenue,
COUNT(ORDER_ID) AS Total_Orders,
ROUND(SUM(TOTAL_AMOUNT) / COUNT(ORDER_ID), 2) AS AOV
FROM orders_ecommerce
GROUP BY Month
ORDER BY Month;
/* 
AOV OPTIMIZATION INSIGHTS:

1. FESTIVE PREMIUM: Dec hit a peak AOV of 1.32L. 
   Strategy: Push high-margin premium electronics specifically during festive windows.

2. EFFICIENCY LOSS: Feb AOV crashed to 44k (3x lower than Dec). 
   Strategy: Introduce EMI offers or "Bundle Deals" to prevent post-festive value drops.

3. OPTIMAL MIX: Sept showed the best balance (High AOV + High Volume). 
   Strategy: Analyze and replicate the product-mix sold in September year-round.
*/


### 3) Weekend vs Weekday Sales (Peak Day Analysis)
SELECT 
CASE WHEN DAYOFWEEK(ORDER_DATE) IN (1, 7) THEN 'Weekend' ELSE 'Weekday' END AS Day_Type,
SUM(TOTAL_AMOUNT) AS Total_Sales,
ROUND((SUM(TOTAL_AMOUNT) / (SELECT SUM(TOTAL_AMOUNT) FROM orders_ecommerce)) * 100, 2) AS Sales_Percentage
FROM orders_ecommerce
GROUP BY Day_Type;

/* 
WEEKDAY VS WEEKEND ANALYSIS:

1. REVENUE SPLIT: Weekdays contribute 70% of total revenue. 
   Action: Marketing budget ka bada hissa (70%) Weekdays par kharch karein.

2. WEEKEND GAP: Weekends sirf 30% revenue de rahe hain. 
   Action: Weekend sales badhane ke liye "Special Sunday Offers" launch karein.
*/

#### 4) INVENTORY MANAGEMENTT
#### GOAL-- THE GOAL IS TO ENSURE OPTIMAL STOCK LEVELS WHILE MINIMIZING COSTS

### 1) IDENTIFYING MONTHLY HIGHEST AND LOWEST SELLING PRODUCTS ACROSS EACH LOCATION
WITH BASE_DATA AS (SELECT DATE_FORMAT(O.ORDER_DATE, '%Y-%m') AS MONTH,
C.LOCATION,OD.PRODUCT_ID,P.NAME,
SUM(OD.QUANTITY) AS TOTAL_QTY,
SUM(OD.QUANTITY * OD.PRICE_PER_UNIT) AS TOTAL_SALES
FROM orders_ecommerce O
JOIN customers_ecommerce C 
ON O.CUSTOMER_ID = C.CUSTOMER_ID
JOIN order_details_ecommerce OD 
ON O.ORDER_ID = OD.ORDER_ID
JOIN products_ecommerce P 
ON OD.PRODUCT_ID = P.PRODUCT_ID
GROUP BY MONTH, C.LOCATION, OD.PRODUCT_ID, P.NAME),
RANKED AS (SELECT *,
ROW_NUMBER() OVER (PARTITION BY MONTH ORDER BY TOTAL_QTY ASC) AS LOW_RANK,
ROW_NUMBER() OVER (PARTITION BY MONTH ORDER BY TOTAL_QTY DESC) AS HIGH_RANK
FROM BASE_DATA)
SELECT MONTH,
MAX(CASE WHEN LOW_RANK = 1 THEN LOCATION END) AS LOW_LOCATION,
MAX(CASE WHEN LOW_RANK = 1 THEN PRODUCT_ID END) AS LOW_PRODUCT_ID,
MAX(CASE WHEN LOW_RANK = 1 THEN NAME END) AS LOW_PRODUCT_NAME,
MAX(CASE WHEN LOW_RANK = 1 THEN TOTAL_QTY END) AS LOW_QTY,
MAX(CASE WHEN LOW_RANK = 1 THEN TOTAL_SALES END) AS LOW_SALES,
MAX(CASE WHEN HIGH_RANK = 1 THEN LOCATION END) AS HIGH_LOCATION,
MAX(CASE WHEN HIGH_RANK = 1 THEN PRODUCT_ID END) AS HIGH_PRODUCT_ID,
MAX(CASE WHEN HIGH_RANK = 1 THEN NAME END) AS HIGH_PRODUCT_NAME,
MAX(CASE WHEN HIGH_RANK = 1 THEN TOTAL_QTY END) AS HIGH_QTY,
MAX(CASE WHEN HIGH_RANK = 1 THEN TOTAL_SALES END) AS HIGH_SALES
FROM RANKED
GROUP BY MONTH
ORDER BY MONTH;



### 2) MONTHLY TOP PRODUCT AND ITS CONTRIBUTION TO TOTAL SALES BY LOCATION
WITH PRODUCT_DATA AS (SELECT DATE_FORMAT(O.ORDER_DATE, '%Y-%m') AS MONTH,
C.LOCATION,P.PRODUCT_ID,P.NAME,
SUM(OD.QUANTITY) AS TOTAL_QTY,
SUM(OD.QUANTITY * OD.PRICE_PER_UNIT) AS TOTAL_SALES
FROM orders_ecommerce O
JOIN customers_ecommerce C 
ON O.CUSTOMER_ID = C.CUSTOMER_ID
JOIN order_details_ecommerce OD 
ON O.ORDER_ID = OD.ORDER_ID
JOIN products_ecommerce P 
ON OD.PRODUCT_ID = P.PRODUCT_ID
GROUP BY MONTH, C.LOCATION, P.PRODUCT_ID, P.NAME),
MONTH_TOTAL AS (SELECT MONTH,LOCATION,SUM(TOTAL_SALES) AS MONTH_TOTAL_SALES
FROM PRODUCT_DATA
GROUP BY MONTH, LOCATION),
RANKED AS (SELECT *,
ROW_NUMBER() OVER (PARTITION BY MONTH ORDER BY TOTAL_SALES DESC) AS RN
FROM PRODUCT_DATA)
SELECT R.MONTH,R.LOCATION,R.PRODUCT_ID,R.NAME,R.TOTAL_QTY,R.TOTAL_SALES,M.MONTH_TOTAL_SALES,
ROUND((R.TOTAL_SALES / M.MONTH_TOTAL_SALES) * 100, 2) AS CONTRIBUTION_PERCENT
FROM RANKED R
JOIN MONTH_TOTAL M
ON R.MONTH = M.MONTH 
AND R.LOCATION = M.LOCATION
WHERE R.RN = 1
ORDER BY R.MONTH;

### 3)PROVIDE INSIGHTS TO REDUCE INVENTORY COSTS WHILE MAINTAINING PRODUCT AVAILABILITY

-- 1. Transfer stock from low-sales cities to high-demand hubs to save purchase costs.
-- 2. Maximize stock for Laptops/Cameras (High ROI) and minimize for low-value items.
-- 3. Reduce safety stock for accessories like Earbuds to free up frozen capital.
-- 4. Set city-specific reorder points based on local demand trends to avoid overstock.
