CREATE DATABASE churn;
USE churn;

-- ******************* User table************************
CREATE TABLE users (
    user_id INT PRIMARY KEY,
    signup_date DATE NOT NULL,
    acquisition_channel VARCHAR(50),
    gender VARCHAR(10),
    age_group VARCHAR(10),
    account_status VARCHAR(20)
);


-- *************** transaction table****************
CREATE TABLE transactions (
    order_id INT PRIMARY KEY,
    user_id INT,
    order_date DATETIME NOT NULL,
    order_amount DECIMAL(10,2),
    payment_status VARCHAR(20),
    product_category VARCHAR(50),

    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- *************** subscription table ***************
CREATE TABLE subscriptions (
    subscription_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    plan_type VARCHAR(20),
    auto_renewal VARCHAR(5),
    subscription_start_date DATE,
    subscription_end_date DATE,

    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- ************************ app logs*****************
CREATE TABLE app_logs (
    log_id INT PRIMARY KEY,
    user_id INT,
    event_name VARCHAR(50),
    event_timestamp DATETIME,
    device_type VARCHAR(20),

    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

SELECT * FROM users_table;
SELECT * FROM transactions_table;
SELECT * FROM subscription_table;
SELECT * FROM app_logs_table;



-- step -1 ************************************** Data Cleaning******************************
-- 1. Handling Missing Values (NULL Check)
-- Check for NULLs in Transactions
SELECT 
    COUNT(*) - COUNT(order_id) AS missing_order_id,
    COUNT(*) - COUNT(user_id) AS missing_user_id,
    COUNT(*) - COUNT(order_amount) AS missing_amount
FROM Transactions_table;
-- Check for NULLs in users
SELECT
COUNT(*) - COUNT(user_id) AS missing_user_id,
COUNT(*) - COUNT(signup_date) AS missing_signup,
COUNT(*) - COUNT(acquisition_channel) AS missing_acquisition_channel,
COUNT(*) - COUNT(gender) AS missing_gender,
COUNT(*) - COUNT(age_group) AS missing_age_group,
COUNT(*) - COUNT(account_status) AS missing_account_status
FROM users_table;
-- Check for nullls in subscription table
SELECT 
	COUNT(*)-COUNT(user_id) AS missing_userid,
    COUNT(*)-COUNT(plan_type) AS missing_plan_type,
    COUNT(*)-COUNT(auto_renewal) AS missing_auto_renewal,
    COUNT(*)-COUNT(subscription_start_date) AS missing_subscription_start_date,
    COUNT(*)-COUNT(subscription_end_date) AS missing_subscription_end_date
FROM subscription_table;

-- Check for nullls in APP table
SELECT 
	COUNT(*)-COUNT(log_id) AS missing_log_id,
    COUNT(*)-COUNT(user_id) AS missing_user_id,
    COUNT(*)-COUNT(event_name) AS missing_event_name,
    COUNT(*)-COUNT(event_timestamp) AS missing_event_timestamp,
    COUNT(*)-COUNT(device_type) AS missing_device_type
FROM app_logs_table;

SELECT 
    user_id,
    age_group, -- Jo aapka original column hai
    CASE 
        WHEN age_group = '18-24' THEN 'Young Adults'
        WHEN age_group = '25-34' THEN 'Adults'
        WHEN age_group = '35-44' THEN 'Mid-Age Adults'
        WHEN age_group = '45-54' THEN 'Senior Professionals'
        WHEN age_group = '55+'   THEN 'Seniors'
        ELSE 'Other' 
    END AS age_group_category
FROM users_table;

ALTER TABLE users_table 
ADD COLUMN age_group_category VARCHAR(50);

-- 1. Safe mode ko off karo
SET SQL_SAFE_UPDATES = 0;

-- 2. Ab apni query run karo
UPDATE users_table 
SET age_group_category = CASE 
        WHEN age_group = '18-24' THEN 'Young Adults'
        WHEN age_group = '25-34' THEN 'Adults'
        WHEN age_group = '35-44' THEN 'Mid-Age Adults'
        WHEN age_group = '45-54' THEN 'Senior Professionals'
        WHEN age_group = '55+'   THEN 'Seniors'
        ELSE 'Other' 
    END;

-- 3. Kaam khatam hone ke baad safe mode wapas on kar do (Good practice)
SET SQL_SAFE_UPDATES = 1;


ALTER TABLE app_logs_table
ADD COLUMN event_date DATE,
ADD COLUMN event_time TIME;
SET SQL_SAFE_UPDATES = 0;

UPDATE app_logs_table
SET 
  event_date = DATE(event_timestamp),
  event_time = TIME(event_timestamp)
WHERE log_id IS NOT NULL;
SET SQL_SAFE_UPDATES = 1;


-- *********************************** Step 2: Business Discovery & KPI Calculation.*****************************
-- -------.1) Executive Summary (Overview Page
-- A) What is the total revenue generated to date?
CREATE VIEW total_revenue AS
SELECT CONCAT(ROUND(SUM(order_amount)/1000000, 2), 'M') AS total_revenue
FROM transactions_table;

-- B)	What is the total number of orders placed?
CREATE VIEW total_ORDERS AS
SELECT COUNT(order_id) AS TOTAL_ORDER
FROM transactions_table;

-- C)How many unique customers have transacted?
CREATE VIEW total_UNIQ_CUSTOMER AS
SELECT COUNT(DISTINCT user_id) AS TOTAL_uniqCustomer
FROM transactions_table;

-- D)What is the Overall Average Order Value (AOV)?
CREATE VIEW AOV AS
SELECT ROUND(SUM(order_amount)/COUNT(order_id),2) AS AOV
FROM transactions_table
WHERE payment_status="Success";

-- E)What is the total number of successful vs. failed transactions?
CREATE VIEW TRANSACTION_DISTIBUTION1  AS
SELECT 
    payment_status, 
    COUNT(order_id) AS Total_Transactions,
    ROUND(COUNT(order_id) * 100.0 / (SELECT COUNT(*) FROM transactions_table),2) AS Percentage
FROM transactions_table
GROUP BY payment_status;
-- F) What is the month-on-month revenue growth rate?
CREATE VIEW MoM AS
WITH Monthly_Rev AS (
    SELECT
        DATE_FORMAT(order_date,'%Y-%m') AS month,   -- numeric month format
        SUM(order_amount) AS revenue                -- spelling corrected
    FROM transactions_table
    WHERE payment_status = 'Success'
    GROUP BY 1
)
SELECT 
    month,
    revenue,
    LAG(revenue) OVER (ORDER BY month) AS previous_month_revenue,
    ROUND(
        ((revenue - LAG(revenue) OVER (ORDER BY month)) / LAG(revenue) OVER (ORDER BY month)) * 100,
        2
    ) AS mom_growth_pct
FROM Monthly_Rev;

-- G) Which product category has generated the highest revenue?
CREATE VIEW product_revanue as
SELECT product_category,round(SUM(order_amount),2) AS Revanue
from transactions_table
group by product_category 
order by product_category desc;
-- H)What is the distribution of orders across different age groups?
create view age_category_disOrder as
SELECT 
    u.age_group_category,
    COUNT(t.order_id) AS total_orders
FROM users_table u
JOIN transactions_table t ON u.user_id = t.user_id
GROUP BY u.age_group_category
ORDER BY total_orders DESC;

create view age_group_distOrder as
SELECT 
    u.age_group,
    COUNT(t.order_id) AS total_orders
FROM users_table u
JOIN transactions_table t ON u.user_id = t.user_id
GROUP BY u.age_group
ORDER BY total_orders DESC;

-- I)How many customers have made more than one purchase?
create view repeated_customer as
SELECT COUNT(*) AS repeat_customers_count
FROM (
    SELECT user_id
    FROM transactions_table
    GROUP BY user_id
    HAVING COUNT(order_id) > 1
) AS repeat_users;

-- J) What is the total revenue split by payment method?
create view payment_revanueP as
SELECT 
    payment_status,
    SUM(order_amount) AS total_revenue,
    ROUND(SUM(order_amount) * 100.0 / SUM(SUM(order_amount)) OVER (), 2) AS rev_percentage
FROM transactions_table
GROUP BY payment_status;


-- K) What is the average number of orders per customer?
create view AVG_ORDER_PERCUST AS
SELECT 
    ROUND(COUNT(order_id) / COUNT(DISTINCT user_id), 2) AS avg_orders_per_customer
FROM transactions_table;

-- #################################################################################################################################################################################################

-- ***************************2. Customer Retention & Churn (Deep Dive)************************************
-- Q1: What is the overall Customer Churn Rate percentage for the entire business?
CREATE VIEW CUSTOMER_churnRATE_PER AS
SELECT 
    COUNT(CASE WHEN DATEDIFF(CURRENT_DATE, last_order_date) > 90 THEN 1 END) AS Churned_Users,
    COUNT(*) AS Total_Users,
    ROUND(
        COUNT(CASE WHEN DATEDIFF(CURRENT_DATE, last_order_date) > 90 THEN 1 END) * 100.0 
        / COUNT(*), 
    2) AS Churn_Rate_Percentage
FROM (
    SELECT user_id, MAX(order_date) AS last_order_date 
    FROM transactions_table
    GROUP BY user_id
) AS User_Last_Activity;

SELECT 
    COUNT(*) AS Active_Users
FROM (
    SELECT user_id, MAX(order_date) AS last_order_date 
    FROM transactions_table
    GROUP BY user_id
) t
WHERE DATEDIFF(CURRENT_DATE, last_order_date) <= 90;

--  Q2: Identify the list of Dormant Customers who have not placed an order in the last 90 days.
SELECT user_id, MAX(order_date) AS last_purchase
FROM transactions_table
GROUP BY user_id
HAVING DATEDIFF('2024-12-31', last_purchase) > 90;

-- •	Q3: Inter-Purchase Gap – What is the average number of days between two consecutive successful orders (to understand the natural buying cycle)?
create view Purchase_Gap as
WITH OrderGaps AS (
    SELECT 
        user_id,
        order_date,
        LAG(order_date) OVER (PARTITION BY user_id ORDER BY order_date) AS previous_order_date
    FROM transactions_table
)
SELECT 
    ROUND(AVG(DATEDIFF(order_date, previous_order_date)), 0) AS Avg_Days_Between_Orders
FROM OrderGaps
WHERE previous_order_date IS NOT NULL;


-- •	Q4: Demographic Attrition – Which Age Group Category (from users_table) has the highest churn rate?
WITH User_Status AS (
    SELECT user_id, MAX(order_date) AS last_order
    FROM transactions_table
    GROUP BY user_id
)
SELECT 
    u.age_group_category,
    COUNT(u.user_id) AS total_users,
    COUNT(CASE WHEN DATEDIFF('2024-12-31', s.last_order) > 90 THEN 1 END) AS churned_users,
    ROUND(COUNT(CASE WHEN DATEDIFF('2024-12-31', s.last_order) > 90 THEN 1 END) * 100.0 / COUNT(u.user_id), 2) AS churn_rate
FROM users_table u
JOIN User_Status s ON u.user_id = s.user_id
GROUP BY 1
ORDER BY churn_rate DESC;

-- •	Q5: Channel Quality Analysis – Which Acquisition Channel brings in the most loyal customers vs. the highest churned customers?
SELECT 
    u.acquisition_channel,
    COUNT(u.user_id) AS total_acquired,
    ROUND(COUNT(CASE WHEN DATEDIFF('2024-12-31', t.last_order) > 90 THEN 1 END) * 100.0 / COUNT(u.user_id), 2) AS churn_rate
FROM users_table u
JOIN (SELECT user_id, MAX(order_date) AS last_order FROM transactions_table GROUP BY 1) t 
ON u.user_id = t.user_id
GROUP BY 1
ORDER BY churn_rate ASC; -- ASC isliye taaki loyal channel sabse upar dikhe


-- •	Q6: Payment Friction Impact – Do customers who experience a 'Failed' payment status have a higher probability of churning compared to 'Success' users?
SELECT 
    t.payment_status,
    COUNT(DISTINCT t.user_id) AS unique_users,
    ROUND(COUNT(CASE WHEN DATEDIFF('2024-12-31', last_act.max_date) > 90 THEN 1 END) * 100.0 / COUNT(DISTINCT t.user_id), 2) AS churn_rate
FROM transactions_table t
JOIN (SELECT user_id, MAX(order_date) AS max_date FROM transactions_table GROUP BY 1) last_act 
ON t.user_id = last_act.user_id
GROUP BY 1;

-- •	Q7: Subscription Risk Assessment – Based on the Subscription Table, what percentage of users have disabled 'Auto-Renewal', and which plan (Basic/Premium) is at highest risk?
SELECT 
    plan_type,
    COUNT(user_id) AS total_subscribers,
    SUM(CASE WHEN auto_renewal = 'No' THEN 1 ELSE 0 END) AS disabled_renewal_count,
    ROUND(SUM(CASE WHEN auto_renewal = 'No' THEN 1 ELSE 0 END) * 100.0 / COUNT(user_id), 2) AS risk_percentage
FROM subscription_table
GROUP BY 1;
select * from subscription_table;

-- •	Q8: App Usage vs. Churn – Based on App_Logs, what is the average number of Login events for churned users versus retained users in their last 30 days of activity?
WITH Churn_Status AS (
    SELECT user_id, 
    CASE WHEN DATEDIFF('2024-12-31', MAX(order_date)) > 90 THEN 'Churned' ELSE 'Retained' END AS status
    FROM transactions_table GROUP BY 1
)
SELECT 
    cs.status,
    ROUND(COUNT(l.log_id) * 1.0 / COUNT(DISTINCT cs.user_id), 2) AS avg_logins
FROM Churn_Status cs
LEFT JOIN app_logs_table l ON cs.user_id = l.user_id 
    AND l.event_name = 'Login' 
    AND l.event_timestamp >= DATE_SUB('2024-12-31', INTERVAL 30 DAY)
GROUP BY 1;

-- 	Q9: Feature-Driven Churn – Identify if users who triggered a 'Contact_Support' event in App_Logs show a higher churn rate than those who didn't.

SELECT 
    CASE WHEN l.user_id IS NOT NULL THEN 'Contacted Support' ELSE 'No Support Contact' END AS support_interaction,
    COUNT(DISTINCT u.user_id) AS total_users,
    ROUND(COUNT(CASE WHEN DATEDIFF('2024-12-31', t.last_order) > 90 THEN 1 END) * 100.0 / COUNT(DISTINCT u.user_id), 2) AS churn_rate
FROM users_table u
LEFT JOIN (SELECT DISTINCT user_id FROM app_logs_table WHERE event_name = 'Contact_Support') l ON u.user_id = l.user_id
JOIN (SELECT user_id, MAX(order_date) AS last_order FROM transactions_table GROUP BY 1) t ON u.user_id = t.user_id
GROUP BY 1;

-- •	Q10: High-Value Churn (LTV) – What is the total revenue loss (LTV) from customers who churned in the last 6 months?
SELECT 
    SUM(order_amount) AS total_revenue_lost
FROM transactions_table
WHERE user_id IN (
    SELECT user_id 
    FROM transactions_table
    GROUP BY user_id 
    HAVING DATEDIFF('2024-12-31', MAX(order_date)) > 90
)
AND order_date >= DATE_SUB('2024-12-31', INTERVAL 6 MONTH);


-- ******************** .3) Demographic Insights (User Profile)************************************************************
-- •  Q1: Which Age Group Category contributes the highest percentage to the total revenue?
CREATE VIEW HIGEST_REVANUR_AGEGROUP AS
SELECT 
    u.age_group_category,
    ROUND(SUM(t.order_amount),2) AS total_revenue,
    ROUND(SUM(t.order_amount) * 100.0 / (SELECT SUM(order_amount) FROM transactions_table WHERE payment_status='Success'), 2) AS revenue_share_pct
FROM users_table u
JOIN transactions_table t ON u.user_id = t.user_id
WHERE t.payment_status = 'Success'
GROUP BY 1
ORDER BY total_revenue DESC;

-- •  Q2: What is the Gender-wise distribution of the total customer base (Male vs. Female ratio)?
CREATE VIEW GENDER_DISTIBUTION AS
SELECT 
    gender,
    COUNT(user_id) AS total_customers,
    ROUND(COUNT(user_id) * 100.0 / (SELECT COUNT(*) FROM users_table), 2) AS gender_percentage
FROM users_table
GROUP BY gender;


-- •  Q3: Which acquisition_channel has the highest density of 'Active' users (users who ordered in the last 90 days)?
SELECT 
    u.acquisition_channel,
    COUNT(DISTINCT u.user_id) AS active_customer_count
FROM users_table u
JOIN (
    SELECT user_id, MAX(order_date) AS last_order 
    FROM transactions_table 
    GROUP BY user_id
) t ON u.user_id = t.user_id
WHERE DATEDIFF('2024-12-31', t.last_order) <= 90 -- Sirf Active Users
GROUP BY u.acquisition_channel
ORDER BY active_customer_count DESC;

-- Q4: What is the Average Order Value (AOV) breakdown for each Age Group to identify high-spending segments?
CREATE VIEW vw_age_group_aov AS
SELECT 
    u.age_group_category,
    round(SUM(t.order_amount),2) AS total_revenue,
    COUNT(t.order_id) AS total_orders,
    ROUND(SUM(t.order_amount) / COUNT(t.order_id), 2) AS avg_order_value
FROM users_table u
JOIN transactions_table t ON u.user_id = t.user_id
WHERE t.payment_status = 'Success'
GROUP BY 1;


-- Q5: Which Acquisition Channel is most effective for acquiring 'Seniors' (55+) versus 'Young Adults' (18-24)?
SELECT 
    u.age_group_category,
    u.acquisition_channel,
    COUNT(u.user_id) AS user_count
FROM users_table u
WHERE u.age_group_category IN ('Seniors', 'Young Adults')
GROUP BY 1, 2
ORDER BY 1, 3 DESC;

-- •  Q6: What is the average Account Age (Tenure) of the top 10% highest-spending customers?
WITH Customer_Spending AS (
    SELECT 
        user_id, 
        SUM(order_amount) AS total_spent,
        PERCENT_RANK() OVER (ORDER BY SUM(order_amount) DESC) AS spending_rank
    FROM transactions_table
    WHERE payment_status = 'Success'
    GROUP BY user_id
)
SELECT 
    ROUND(AVG(DATEDIFF('2024-12-31', u.signup_date)), 0) AS avg_days_as_customer
FROM users_table u
JOIN Customer_Spending cs ON u.user_id = cs.user_id
WHERE cs.spending_rank <= 0.10; 


-- Q7: How are 'Premium' vs. 'Basic' plan users distributed across different Geographical Locations (Cities)?
CREATE VIEW vw_plan_city_distribution AS
SELECT 
    u.acquisition_channel,
    s.plan_type,
    COUNT(u.user_id) AS user_count
FROM users_table u
JOIN Subscription_Table s ON u.user_id = s.user_id
GROUP BY 1, 2;

-- Q8: What are the Top 3 Product Categories preferred by Female customers versus Male customers?
WITH Category_Rank AS (
    SELECT 
        u.gender,
        t.product_category,
        COUNT(t.order_id) AS order_count,
        RANK() OVER (PARTITION BY u.gender ORDER BY COUNT(t.order_id) DESC) AS rank_no
    FROM users_table u
    JOIN transactions_table t ON u.user_id = t.user_id
    GROUP BY 1, 2
)
SELECT * FROM Category_Rank WHERE rank_no <= 3;

-- Q9: What is the total Revenue Contribution and average spend of customers acquired specifically through 'Referrals'?

SELECT
    COUNT(DISTINCT t.user_id) AS total_referral_users,
    SUM(t.order_amount) AS total_revenue,
    ROUND(AVG(t.order_amount), 2) AS avg_spend_per_order
FROM transactions_table t
JOIN users_table u 
    ON t.user_id = u.user_id
WHERE u.acquisition_channel = 'Referral'
  AND t.payment_status = 'Success';
  
  -- Q10: Which Device Type (Android, iOS, Web) is most commonly used by the highest revenue-generating demographic?
  WITH Top_Age_Group AS (
    SELECT u.age_group_category
    FROM users_table u
    JOIN transactions_table t ON u.user_id = t.user_id
    GROUP BY 1 ORDER BY SUM(t.order_amount) DESC LIMIT 1
)
SELECT 
    l.device_type,
    COUNT(l.log_id) AS activity_count
FROM app_logs_table l
JOIN users_table u ON l.user_id = u.user_id
WHERE u.age_group_category = (SELECT age_group_category FROM Top_Age_Group)
GROUP BY 1
ORDER BY 2 DESC;

-- *************************4) . Behavioral & Product Analysis*************************************************

-- Q1: What is the Conversion Rate from the 'Add_to_Cart' event to a successful 'Purchase'?
CREATE VIEW vw_cart_to_purchase_rate AS
SELECT 
    (SELECT COUNT(DISTINCT user_id) FROM transactions_table WHERE payment_status = 'Success') * 100.0 / 
    (SELECT COUNT(DISTINCT user_id) FROM app_logs_table WHERE event_name = 'Add_to_Cart') AS conversion_rate;

-- Q2: Which Product Category has the highest View-to-Purchase ratio, indicating high purchase intent?
WITH Category_Views AS (
    SELECT 
        t.product_category,
        COUNT(*) AS total_views
    FROM app_logs_table l
    JOIN transactions_table t 
        ON l.user_id = t.user_id
    WHERE l.event_name = 'Product_View'
    GROUP BY t.product_category
),
Category_Sales AS (
    SELECT 
        product_category,
        COUNT(*) AS total_sales
    FROM transactions_table
    WHERE payment_status = 'Success'
    GROUP BY product_category
)
SELECT 
    v.product_category,
    v.total_views,
    s.total_sales,
    ROUND((s.total_sales * 100.0 / v.total_views), 2) AS view_to_purchase_pct
FROM Category_Views v
JOIN Category_Sales s 
    ON v.product_category = s.product_category
ORDER BY view_to_purchase_pct DESC;

-- Q3: What is the most frequent 'Last Event' performed by users before they become inactive (Churned)?
WITH Churned_Users AS (
    SELECT user_id FROM transactions_table 
    GROUP BY user_id HAVING DATEDIFF('2024-12-31', MAX(order_date)) > 90
),
Last_Log AS (
    SELECT l.user_id, l.event_name,
    ROW_NUMBER() OVER(PARTITION BY l.user_id ORDER BY l.event_timestamp DESC) as rank_desc
    FROM app_logs_table l
    JOIN Churned_Users cu ON l.user_id = cu.user_id
)
SELECT event_name, COUNT(*) AS frequency
FROM Last_Log
WHERE rank_desc = 1
GROUP BY event_name
ORDER BY frequency DESC;

-- •  Q4: Is there a positive correlation between the Frequency of Logins and the Total Monetary Spend of a user?
CREATE VIEW vw_behavioral_correlation AS
WITH User_Activity AS (
    SELECT user_id, COUNT(*) AS login_count 
    FROM app_logs_table WHERE event_name = 'Login' GROUP BY 1
),
User_Spend AS (
    SELECT user_id, SUM(order_amount) AS total_spent 
    FROM transactions_table WHERE payment_status = 'Success' GROUP BY 1
)
SELECT 
    ua.login_count, 
    AVG(us.total_spent) AS avg_spend_at_this_level
FROM User_Activity ua
JOIN User_Spend us ON ua.user_id = us.user_id
GROUP BY 1;
-- Business Insight: Agar graph upar ja raha hai, toh hume users ko app par baar-baar lane ke liye "Daily Rewards" dena chahiye.

-- Q5: What is the App Uninstall Rate specifically among users who experienced a 'Failed' payment status?
CREATE VIEW vw_failed_payment_churn AS
SELECT 
    COUNT(DISTINCT t.user_id) AS total_users_with_failure,
    COUNT(DISTINCT l.user_id) AS uninstalled_users,
    ROUND(COUNT(DISTINCT l.user_id) * 100.0 / COUNT(DISTINCT t.user_id), 2) AS uninstall_rate
FROM transactions_table t
JOIN app_logs_table l ON t.user_id = l.user_id
WHERE t.payment_status = 'Failed' AND l.event_name = 'App_Uninstall';


-- •  Q6: Which Device Type (Android vs. iOS) shows the highest average session activity (total events per user)?
SELECT 
    device_type,
    COUNT(*) AS total_events,
    COUNT(DISTINCT user_id) AS unique_users,
    ROUND(COUNT(*) / COUNT(DISTINCT user_id), 2) AS events_per_user
FROM app_logs_table
GROUP BY 1
ORDER BY events_per_user DESC;

-- : At what Hour of the Day do we see the peak volume for 'Add_to_Cart' events (to schedule marketing push notifications)?
SELECT 
    HOUR(event_timestamp) AS hour_of_day,
    COUNT(*) AS cart_additions
FROM app_logs_table
WHERE event_name = 'Add_to_Cart'
GROUP BY 1
ORDER BY cart_additions DESC;
-- Insight: Agar peak raat 9 baje hai, toh 8:45 par coupon code bhejna best hai.

-- •  Q9: Which Product Category triggers the highest number of 'Contact_Support' logs relative to its sales volume?
SELECT 
    t.product_category,
    COUNT(DISTINCT t.order_id) AS total_orders,
    COUNT(DISTINCT l.log_id) AS support_requests,
    ROUND(COUNT(DISTINCT l.log_id) * 1.0 / COUNT(DISTINCT t.order_id), 4) AS support_to_sales_ratio
FROM transactions_table t
LEFT JOIN app_logs_table l ON t.user_id = l.user_id AND l.event_name = 'Contact_Support'
GROUP BY 1
ORDER BY support_to_sales_ratio DESC;

-- •  Q10: On average, how many 'Product_Views' does a new user perform before making their very first purchase?
WITH First_Purchase AS (
    SELECT user_id, MIN(order_date) AS first_order_date 
    FROM transactions_table GROUP BY 1
)
SELECT 
    AVG(view_count) AS avg_views_before_purchase
FROM (
    SELECT l.user_id, COUNT(*) AS view_count
    FROM app_logs_table l
    JOIN First_Purchase fp ON l.user_id = fp.user_id
    WHERE l.event_name = 'Product_View' AND l.event_timestamp < fp.first_order_date
    GROUP BY l.user_id
) AS sub;


