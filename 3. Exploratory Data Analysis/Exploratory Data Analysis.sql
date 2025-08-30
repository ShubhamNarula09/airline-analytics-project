/* EDA ANALYSIS
1. Verify No Unexpected NULLs in Key Numeric/Categorical Fields
2. Check Range of Delay Values

-- Executive-Level KPIs and SQL Aggregation Strategy
-- 1. Core Operational KPIs
•	On-Time Performance Rate (OTP)
•	Average Arrival Delay (delayed flights only)
•	Average Departure Delay (delayed flights only)
•	Cancellation Rate
•	Diversion Rate
•	Average Taxi-In Time: ground congestion at destination airport
•	Average Taxi-Out Time: ground congestion at origin airport
•	Diversion Rate

*/
-- 2. Delay Contribution KPIs
/*
•	Percentage Contribution of Each Delay Type:
•	AIR_SYSTEM_DELAY
•	SECURITY_DELAY
•	AIRLINE_DELAY
•	LATE_AIRCRAFT_DELAY
•	WEATHER_DELAY
*/
-- 3. Efficiency & Impact KPIs
/*
•	Average Taxi Times
•	Delay per Flight
•	Load Factor Impact
*/

-- 4. Deep-Dive SQL Aggregations
/*

1) Airline Benchmarking:
•	- KPIs by AIRLINE
•	- Rank airlines by OTP, Cancellation Rate, Avg Delay
2) Airport Performance:
•	- KPIs by ORIGIN_AIRPORT and DESTINATION_AIRPORT
•	- Analyze taxi times and delays
3) Temporal Analysis:
•	- KPIs by FLIGHT_DATE, MONTH_NAME, DAY_OF_WEEK_NAME, TIME_OF_DAY_CATEGORY
4) Delay Type Deep Dive:
•	- Contribution of delay types by AIRLINE, 
•	- AIRPORT, and MONTH
5) Route Performance :
•	- Identify routes with highest avg delay or cancellation
6) Diverted Flights Analysis:
•	- Count of diverted flights by AIRLINE, ORIGIN
•	- Cancellation reason distribution
*/

-- 1. Verify No Unexpected NULLs in Key Numeric/Categorical Fields
SELECT
    COUNT(*) AS total_rows,
    SUM(CASE WHEN DEPARTURE_DELAY IS NULL THEN 1 ELSE 0 END) AS null_departure_delay,
    SUM(CASE WHEN ARRIVAL_DELAY IS NULL THEN 1 ELSE 0 END) AS null_arrival_delay,
    SUM(CASE WHEN CANCELLATION_REASON_DESC IS NULL THEN 1 ELSE 0 END) AS null_cancellation_reason_desc,
    SUM(CASE WHEN AIRLINE IS NULL THEN 1 ELSE 0 END) AS null_airline_name,
    SUM(CASE WHEN ORIGIN_AIRPORT IS NULL THEN 1 ELSE 0 END) AS null_origin_airport_name
FROM flights;

-- 2. Check Range of Delay Values
SELECT
    MIN(DEPARTURE_DELAY) AS min_dep_delay,
    MAX(DEPARTURE_DELAY) AS max_dep_delay,
    AVG(DEPARTURE_DELAY) AS avg_dep_delay
FROM flights;

SELECT
	MIN(ARRIVAL_DELAY) AS min_arr_delay,
	MAX(ARRIVAL_DELAY) AS max_arr_delay,
	AVG(ARRIVAL_DELAY) AS avg_arr_delay
FROM flights;

-- Get Median, and Percentile to view distribution

WITH ranked AS (
    SELECT 
        DEPARTURE_DELAY,
        ROW_NUMBER() OVER (ORDER BY DEPARTURE_DELAY) AS rn,
        COUNT(*) OVER () AS total_count
    FROM flights
)
SELECT
    MIN(DEPARTURE_DELAY) AS min_dep_delay,
    MAX(CASE WHEN rn <= total_count * 0.25 THEN DEPARTURE_DELAY END) AS q1_dep_delay,
    MAX(CASE WHEN rn <= total_count * 0.50 THEN DEPARTURE_DELAY END) AS median_dep_delay,
    MAX(CASE WHEN rn <= total_count * 0.75 THEN DEPARTURE_DELAY END) AS q3_dep_delay,
    MAX(DEPARTURE_DELAY) AS max_dep_delay
FROM ranked;



/*
WITH box_data AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY DEPARTURE_DELAY) OVER () AS q1_dep_delay,
        PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY DEPARTURE_DELAY) OVER () AS median_dep_delay,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY DEPARTURE_DELAY) OVER () AS q3_dep_delay,
        DEPARTURE_DELAY
    FROM airline_flight_performance.flights
    WHERE DEPARTURE_DELAY > 0
)
SELECT
    MIN(DEPARTURE_DELAY) AS min_dep_delay,
    MAX(DEPARTURE_DELAY) AS max_dep_delay,
    MIN(q1_dep_delay) AS q1_dep_delay,
    MIN(median_dep_delay) AS median_dep_delay,
    MIN(q3_dep_delay) AS q3_dep_delay
FROM box_data;


-- Arrival Delay box plot stats
WITH box_data AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY ARRIVAL_DELAY) OVER () AS q1_arr_delay,
        PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY ARRIVAL_DELAY) OVER () AS median_arr_delay,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY ARRIVAL_DELAY) OVER () AS q3_arr_delay,
        ARRIVAL_DELAY
	FROM airline_flight_performance.flights
	WHERE ARRIVAL_DELAY > 0
    
)
SELECT
    MIN(ARRIVAL_DELAY) AS min_arr_delay,
    MAX(ARRIVAL_DELAY) AS max_arr_delay,
    MIN(q1_arr_delay) AS q1_arr_delay,
    MIN(median_arr_delay) AS median_arr_delay,
    MIN(q3_arr_delay) AS q3_arr_delay
FROM box_data;
*/

-- 1. Core Operational KPIs

-- On-Time Performance Rate (OTP)
SELECT ROUND(COUNT(*)/(SELECT COUNT(id) AS total_flights FROM flights)*100.0,2) AS otp_rate
FROM flights
WHERE ARRIVAL_DELAY <= 15;

-- Average Arrival Delay (delayed flights only)
SELECT AVG(ARRIVAL_DELAY) AS avg_arrival_delay 
FROM flights 
WHERE ARRIVAL_DELAY > 0;

-- Average Departure Delay (delayed flights only)
SELECT AVG(DEPARTURE_DELAY) As avg_departure_delay
FROM flights 
WHERE DEPARTURE_DELAY > 0;

-- Cancellation Rate
SELECT ROUND(COUNT(*)/(SELECT COUNT(id) AS total_flights FROM flights)*100.0,2) AS cancellation_rate
FROM flights
WHERE CANCELLED = 1;

-- Diversion Rate
SELECT ROUND(COUNT(*)/(SELECT COUNT(id) AS total_flights FROM flights)*100.0,2) AS diversion_rate
FROM flights
WHERE DIVERTED = 1;

-- Average Taxi-In Time: ground congestion at destination airport
SELECT 
  ROUND(AVG(TAXI_IN), 2) AS avg_taxi_in_time
FROM flights
WHERE CANCELLED = 0;

-- Average Taxi-Out Time: ground congestion at origin airport
SELECT 
  ROUND(AVG(TAXI_OUT), 2) AS avg_taxi_out_time
FROM flights
WHERE TAXI_OUT IS NOT NULL AND CANCELLED = 0;

-- 2. Delay Contribution KPIs
SELECT
  ROUND(SUM(AIR_SYSTEM_DELAY) / SUM(ARRIVAL_DELAY)*100.0, 2) AS pct_air_system_delay,
  ROUND(SUM(SECURITY_DELAY) / SUM(ARRIVAL_DELAY)*100.0, 2) AS pct_security_delay,
  ROUND(SUM(AIRLINE_DELAY) / SUM(ARRIVAL_DELAY)*100.0, 2) AS pct_airline_delay,
  ROUND(SUM(LATE_AIRCRAFT_DELAY) / SUM(ARRIVAL_DELAY)*100.0, 2) AS pct_late_aircraft_delay,
  ROUND(SUM(WEATHER_DELAY) / SUM(ARRIVAL_DELAY)*100.0, 2) AS pct_weather_delay
FROM flights
WHERE ARRIVAL_DELAY > 0;


-- 4) Deep-Dive SQL Aggregations
-- A) Airline Performance Benchmarking

-- Hypothesis
-- a) Smaller/newer airlines might have higher cancellation rates due to less robust networks
-- b) Legacy carriers might have higher Airline Delays due to complex operations

EXPLAIN SELECT
    AIRLINE,
    COUNT(*) AS Total_Flights,
    SUM(CASE WHEN CANCELLED = 1 THEN 1 ELSE 0 END) AS Total_Cancelled_Flights,
    SUM(CASE WHEN ARRIVAL_DELAY <= 15 THEN 1 ELSE 0 END) AS On_Time_Arrivals,
    SUM(CASE WHEN ARRIVAL_DELAY <= 15 THEN 1 ELSE 0 END)/ COUNT(*) AS OTP_Rate,
    (SUM(CASE WHEN CANCELLED = 1 THEN 1 ELSE 0 END)) / COUNT(*) AS Cancellation_Rate,
    AVG(CASE WHEN DEPARTURE_DELAY > 15 THEN DEPARTURE_DELAY ELSE NULL END) AS Avg_Departure_Delay_Delayed_Flights,
    AVG(CASE WHEN ARRIVAL_DELAY > 15 THEN ARRIVAL_DELAY ELSE NULL END) AS Avg_Arrival_Delay_Delayed_Flights
FROM flights
GROUP BY AIRLINE
ORDER BY OTP_Rate DESC;

-- 1 Total Flights per Airline
SELECT
  AIRLINE,
  COUNT(*) AS Total_Flights
FROM flights
GROUP BY AIRLINE;

-- 2 Total Cancelled Flights
SELECT
  AIRLINE,
  COUNT(*) AS Total_Cancelled_Flights
FROM flights
WHERE CANCELLED = 1 
GROUP BY AIRLINE;

-- 3  On-Time Performance Count
SELECT
  AIRLINE,
  COUNT(1) AS On_Time_Arrivals
FROM flights
WHERE ARRIVAL_DELAY <= 15 
GROUP BY AIRLINE;

-- 4 On-Time Performance Rate
-- Step 1: Create temp table for total flights

SET SESSION tmp_table_size = 256000000;
SET SESSION max_heap_table_size = 256000000;
-- Increase session timeouts
SET SESSION wait_timeout = 28800;       -- 8 hours
SET SESSION interactive_timeout = 28800;
SET SESSION net_read_timeout = 120;
SET SESSION net_write_timeout = 120;

CREATE TEMPORARY TABLE airlines_total_flights
SELECT
  AIRLINE,
  COUNT(id) AS Total_Flights
FROM flights
WHERE CANCELLED = 0
GROUP BY AIRLINE;

-- Step 2 : Create temp table for on time flights

CREATE TEMPORARY TABLE airline_on_time_arrivals AS
SELECT
    AIRLINE,
    COUNT(1) AS On_Time_Arrivals
FROM flights
WHERE ARRIVAL_DELAY <= 15
GROUP BY AIRLINE;

-- Join tables
SELECT
    tf.AIRLINE,
    tf.Total_Flights,
    ota.On_Time_Arrivals,
    ROUND(ota.On_Time_Arrivals / tf.Total_Flights, 4) AS OTP_Rate
FROM airlines_total_flights tf
JOIN airline_on_time_arrivals ota ON tf.AIRLINE = ota.AIRLINE
ORDER BY OTP_Rate DESC;

/*
2) Airport Performance (Origin & Destination)
-- Hypotheses
a) Busiest airports may have longer taxi times due to runway congestion.
b) Certain airports consistently report more delays due to infrastructure or weather conditions.
*/

-- Origin Airport
SELECT
    ORIGIN_AIRPORT,
    COUNT(*) AS Total_Departures,
    ROUND(AVG(DEPARTURE_DELAY), 2) AS Avg_Departure_Delay
FROM flights
WHERE CANCELLED = 0 
GROUP BY ORIGIN_AIRPORT
ORDER BY Avg_Departure_Delay DESC;

-- Destination Airport
SELECT
    DESTINATION_AIRPORT,
    COUNT(*) AS Total_Arrivals,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS Avg_Arrival_Delay
FROM flights
GROUP BY DESTINATION_AIRPORT
ORDER BY Avg_Arrival_Delay DESC;

/*
3) Temporal Performance
Hypotheses: 
a) Flights scheduled during early morning or late night tend to have fewer delays.
b) Weekends may have different delay patterns than weekdays.
*/

-- Flights per day
SELECT
    FLIGHT_DATE,
    COUNT(*) AS Daily_Flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS Avg_Delay
FROM flights FORCE INDEX (idx_flight_date)
WHERE CANCELLED = 0
GROUP BY FLIGHT_DATE
ORDER BY FLIGHT_DATE;

-- Monthly Performance
SELECT
    MONTH,
    COUNT(*) AS Monthly_Flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS Avg_Monthly_Delay
FROM flights
GROUP BY MONTH;

-- Day of Week Analysis
SELECT
    DAY_OF_WEEK,
    COUNT(*) AS Total_Flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS Avg_Delay
FROM flights
GROUP BY DAY_OF_WEEK;

/*
4) Delay Type Deep Dive
Hypotheses
a) Weather and air system delays peak seasonally (eg. storms)
b) Security and late aircraft delays are more airline-specific
*/

-- By Airline
SELECT
    AIRLINE,
    ROUND(AVG(AIR_SYSTEM_DELAY), 2) AS Air_System_Delay,
    ROUND(AVG(SECURITY_DELAY), 2) AS Security_Delay,
    ROUND(AVG(WEATHER_DELAY), 2) AS Weather_Delay,
    ROUND(AVG(LATE_AIRCRAFT_DELAY), 2) AS Late_Aircraft_Delay,
    ROUND(AVG(AIRLINE_DELAY), 2) AS Airline_Delay
FROM (
    SELECT * FROM flights WHERE CANCELLED = 0
) AS f
GROUP BY AIRLINE
ORDER BY Airline_Delay DESC;

-- By Month
SELECT
    MONTH,
    ROUND(AVG(AIR_SYSTEM_DELAY), 2) AS Air_System_Delay,
    ROUND(AVG(WEATHER_DELAY), 2) AS Weather_Delay
FROM flights
GROUP BY MONTH
ORDER BY MONTH;


/*
5) Route Performance
Hypotheses
a) Long-haul routes may have higher delays due to complexity.
b) Regional routes may show high cancellation rates due to less demand.
*/

SELECT
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    DISTANCE,
    COUNT(*) AS Total_Flights,
    ROUND(AVG(ARRIVAL_DELAY), 2) AS Avg_Arrival_Delay,
    ROUND(SUM(CANCELLED) / COUNT(*), 4) AS Cancellation_Rate
FROM flights
GROUP BY ORIGIN_AIRPORT, DESTINATION_AIRPORT, DISTANCE
HAVING COUNT(*) > 100;



/*
6) Diverted Flights Analysis
Hypotheses
a) Diversions may be concentrated around high-traffic or weather-sensitive airports.
b) A few airlines may be having higher diversions.alter
*/

SELECT
    AIRLINE,
    COUNT(*) AS Diverted_Flights
FROM flights
WHERE DIVERTED = 1
GROUP BY AIRLINE
ORDER BY Diverted_Flights DESC;

SELECT
    ORIGIN_AIRPORT,
    COUNT(*) AS Diverted_Flights
FROM flights
WHERE DIVERTED = 1
GROUP BY ORIGIN_AIRPORT
ORDER BY Diverted_Flights DESC;

-- Reason for cancellation
SELECT
    CANCELLATION_REASON_DESC,
    COUNT(*) AS Cancel_Count
FROM flights
WHERE CANCELLED = 1
GROUP BY CANCELLATION_REASON_DESC;



