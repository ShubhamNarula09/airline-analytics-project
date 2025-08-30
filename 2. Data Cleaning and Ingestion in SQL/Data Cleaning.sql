/*
Phase 2: Data Cleaning, Preparation & Integration (SQL)
====================================================================================
Executive Summary: Handling Missing Values in MySQL for Flight Dataset
====================================================================================

Objective:
----------
Investigate and appropriately handle missing (NULL) values across flight data fields
to ensure clean, analysis-ready datasets for Power BI dashboards and reporting.

------------------------------------------------------------------------------------
1. Field Categorization & Handling Strategy
------------------------------------------------------------------------------------

A) Good Data Quality Fields (No NULLs):
   - Fields are complete and reliable.
   - No imputation or transformation required.

B) Fields with Some NULLs (Operational Gaps):
   - Tail Number:
       • NULLs primarily seen in origin airports like LGA, BOS, DCA.
       • Likely due to regional carriers or shuttle services not reporting this data.
       • Dropped from Power BI load due to limited relevance to final analysis.

   - Scheduled Time Fields (e.g., Scheduled Arrival/Departure):
       • NULLs imputed using average values derived from:
         Airline + Origin Airport + Destination Airport
       • Ensures logical, route-specific approximations.

C) Fields with Significant NULLs:
   - Includes: ELAPSED_TIME, AIR_TIME, ARRIVAL_TIME, ARRIVAL_DELAY
              TAXI_IN, WHEELS_ON

   - Pattern:
       • These are primarily missing in diverted or cancelled flights.
       • WN, OO, EV (low-cost/regional) responsible for ~58.2% of such NULLs.

   - Action Taken:
       • For Diverted Flights → Set all above fields to `-1` to flag diversion.
       • For Cancelled Flights → Set to `0` where applicable (e.g., elapsed/air time).

D) Delay Reason Columns (Mostly NULLs):
   - Observation:
       • Flights with ARRIVAL_DELAY < 15 minutes have NO NULLs in delay components.
       • NULLs appear only in flights with ARRIVAL_DELAY ≥ 15 minutes.
       • This confirms proper data entry—delay reasons are only recorded for significant delays.



------------------------------------------------------------------------------------
2. Final Outcome
------------------------------------------------------------------------------------
All fields are either cleaned, imputed, flagged, or excluded.
====================================================================================
*/

-- SET UP GLOBAL VARIABLES
Use airline_flight_performance;
SET SQL_SAFE_UPDATES = 0;

-- STEP 1) Handling Missing Values
-- Check for Missing Values
SELECT 
    COUNT(*)
FROM
    Flights;

SELECT 
    SUM(CASE
        WHEN YEAR IS NULL THEN 1
        ELSE 0
    END) AS null_years,
    SUM(CASE
        WHEN MONTH IS NULL THEN 1
        ELSE 0
    END) AS null_months,
    SUM(CASE
        WHEN DAY IS NULL THEN 1
        ELSE 0
    END) AS null_days,
    SUM(CASE
        WHEN DAY_OF_WEEK IS NULL THEN 1
        ELSE 0
    END) AS null_day_of_week
FROM
    flights;

-- Flight identifiers
SELECT 
    SUM(CASE
        WHEN AIRLINE IS NULL THEN 1
        ELSE 0
    END) AS null_airline,
    SUM(CASE
        WHEN FLIGHT_NUMBER IS NULL THEN 1
        ELSE 0
    END) AS null_flight_number,
    SUM(CASE
        WHEN TAIL_NUMBER IS NULL THEN 1
        ELSE 0
    END) AS null_tail_number
FROM
    flights;

-- Origin/Destination
SELECT 
    SUM(CASE
        WHEN ORIGIN_AIRPORT IS NULL THEN 1
        ELSE 0
    END) AS null_origin_airport,
    SUM(CASE
        WHEN DESTINATION_AIRPORT IS NULL THEN 1
        ELSE 0
    END) AS null_destination_airport
FROM
    flights;


-- Schedule and Actual time
SELECT 
    SUM(SCHEDULED_DEPARTURE IS NULL) AS null_scheduled_departure,
    SUM(DEPARTURE_TIME IS NULL AND CANCELLED = 0) AS null_departure_time,
    SUM(WHEELS_OFF IS NULL AND CANCELLED = 0) AS null_wheels_off,
    SUM(WHEELS_ON IS NULL AND CANCELLED = 0) AS null_wheels_on,
    SUM(TAXI_OUT IS NULL AND CANCELLED = 0) AS null_taxi_out,
    SUM(TAXI_IN IS NULL AND CANCELLED = 0) AS null_taxi_in,
    SUM(SCHEDULED_ARRIVAL IS NULL) AS null_scheduled_arrival,
    SUM(ARRIVAL_TIME IS NULL AND CANCELLED = 0) AS null_arrival_time,
    SUM(SCHEDULED_TIME IS NULL) AS null_scheduled_time,
    SUM(ELAPSED_TIME IS NULL) AS null_elapsed_time,
    SUM(AIR_TIME IS NULL AND CANCELLED = 0) AS null_air_time
FROM
    flights;

-- Delay Related
SELECT 
    SUM(DEPARTURE_DELAY IS NULL
        AND CANCELLED = 0) AS null_departure_delay,
    SUM(ARRIVAL_DELAY IS NULL AND CANCELLED = 0) AS null_arrival_delay,
    SUM(AIR_SYSTEM_DELAY IS NULL
        AND CANCELLED = 0) AS null_air_system_delay,
    SUM(SECURITY_DELAY IS NULL AND CANCELLED = 0) AS null_security_delay,
    SUM(AIRLINE_DELAY IS NULL AND CANCELLED = 0) AS null_airline_delay,
    SUM(LATE_AIRCRAFT_DELAY IS NULL
        AND CANCELLED = 0) AS null_late_aircraft_delay,
    SUM(WEATHER_DELAY IS NULL AND CANCELLED = 0) AS null_weather_delay
FROM
    flights;

-- Cancellation and diversions
SELECT 
    SUM(CANCELLED IS NULL) AS null_cancelled_flag,
    SUM(CANCELLED = 1
        AND CANCELLATION_REASON IS NULL) AS null_cancellation_reason,
    SUM(DIVERTED IS NULL) AS null_diverted
FROM
    flights;

-- Distance
SELECT 
    SUM(DISTANCE IS NULL) AS null_distance
FROM
    flights;


-- 2. Fields with Some Nulls (Potential Operational Gaps)
-- A) TAIL_NUMBER: 14721 nulls
-- Action: A.1) Check which airlines have most missing tail numbers


SELECT 
    COUNT(*) AS missing_tail_count
FROM
    flights
WHERE
    TAIL_NUMBER IS NULL;

SELECT 
    AIRLINE, COUNT(*) AS missing_tail_count
FROM
    flights
WHERE
    TAIL_NUMBER IS NULL
GROUP BY AIRLINE
ORDER BY missing_tail_count DESC;

-- Conclusion: US Airways (US) and United Airlines (UA) contribute over 70% of all missing tail numbers — suggests systemic logging or import issues(might be associated with specific origin/dest airports).

SELECT 
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    COUNT(*) AS missing_tail_count
FROM
    flights
WHERE
    TAIL_NUMBER IS NULL
GROUP BY ORIGIN_AIRPORT , DESTINATION_AIRPORT
ORDER BY missing_tail_count DESC
LIMIT 10;

-- Conclusion: Top 3 origin airports: LGA, BOS, and DCA which are part of the Northeast Corridor, likely serviced by regional carriers or shuttles.

SELECT 
    *
FROM
    flights
WHERE
    SCHEDULED_TIME IS NULL;

/** Imputation Strategy: 
Missing SCHEDULED_TIME values were imputed using the average scheduled time of the same 
flight (AIRLINE, FLIGHT_NUMBER, ORIGIN, DESTINATION) to maintain route-specific accuracy.
**/

UPDATE flights f
        JOIN
    (SELECT 
        AIRLINE,
            ORIGIN_AIRPORT,
            DESTINATION_AIRPORT,
            ROUND(AVG(SCHEDULED_TIME)) AS avg_sched_time
    FROM
        flights
    WHERE
        SCHEDULED_TIME IS NOT NULL
    GROUP BY AIRLINE , ORIGIN_AIRPORT , DESTINATION_AIRPORT) AS a ON f.AIRLINE = a.AIRLINE
        AND f.ORIGIN_AIRPORT = a.ORIGIN_AIRPORT
        AND f.DESTINATION_AIRPORT = a.DESTINATION_AIRPORT 
SET 
    f.SCHEDULED_TIME = a.avg_sched_time
WHERE
    f.SCHEDULED_TIME IS NULL;

SELECT 
    SUM(SCHEDULED_TIME IS NULL AND CANCELLED = 0) AS null_SCHEDULED_TIME
FROM
    flights;
 
-- 3. Fields with Significant Nulls
-- STEP 1) ELAPSED_TIME(105071 missing values), AIR_TIME, ARRIVAL_DELAY have 15187 missing values each. Check if this is aligned with diverted flights, indicating likely system or data logging issues.

SELECT 
    COUNT(*)
FROM
    flights
WHERE
    DIVERTED = 1;

-- Confirming if AIR_TIME, ARRIVAL_DELAY nulls align with divereted and non cancelled flights 
-- Air time
SELECT 
    COUNT(*) AS total_null_air_time,
    SUM(CASE
        WHEN DIVERTED = 1 AND CANCELLED = 0 THEN 1
        ELSE 0
    END) AS null_air_time_diverted_not_cancelled,
    SUM(CASE
        WHEN DIVERTED = 0 AND CANCELLED = 0 THEN 1
        ELSE 0
    END) AS null_air_time_not_diverted_not_cancelled
FROM
    flights
WHERE
    AIR_TIME IS NULL;

-- Arrival Delay
SELECT 
    COUNT(*) AS total_arrival_delay,
    SUM(CASE
        WHEN DIVERTED = 1 AND CANCELLED = 0 THEN 1
        ELSE 0
    END) AS null_arrival_delay_diverted_not_cancelled,
    SUM(CASE
        WHEN DIVERTED = 0 AND CANCELLED = 0 THEN 1
        ELSE 0
    END) AS null_arrival_delay_not_diverted_not_cancelled
FROM
    flights
WHERE
    ARRIVAL_DELAY IS NULL;

-- Elapsed Time
SELECT 
    COUNT(*) AS total_elapsed_time,
    SUM(CASE
        WHEN DIVERTED = 1 AND CANCELLED = 0 THEN 1
        ELSE 0
    END) AS null_elapsed_time_diverted_not_cancelled,
    SUM(CASE
        WHEN DIVERTED = 0 AND CANCELLED = 0 THEN 1
        ELSE 0
    END) AS null_elapsed_time_not_diverted_not_cancelled
FROM
    flights
WHERE
    elapsed_time IS NULL;


/**
The missing values in fields such as AIR_TIME, ELAPSED_TIME, TAXI_IN, and ARRIVAL_DELAY are primarily due to flights being diverted. 
Since diverted flights do not follow their scheduled routes it is inappropriate to impute values for these records using averages from normal flights

Replace NULL values with 0 for the columns AIR_TIME, ARRIVAL_DELAY, and ELAPSED_TIME only for flights that were:
CANCELLED = 1 and DIVERTED = 0
**/
UPDATE flights 
SET 
    AIR_TIME = COALESCE(AIR_TIME, 0),
    ARRIVAL_DELAY = COALESCE(ARRIVAL_DELAY, 0),
    ELAPSED_TIME = COALESCE(ELAPSED_TIME, 0)
WHERE
    CANCELLED = 1 AND DIVERTED = 0
        AND (AIR_TIME IS NULL
        OR ARRIVAL_DELAY IS NULL
        OR ELAPSED_TIME IS NULL);


-- STEP 2) We observed 2629 missing values in TAXI_IN, ARRIVAL_TIME and WHEELS_ON columns.
SELECT 
    COUNT(*) AS missing_and_diverted
FROM
    flights
WHERE
    TAXI_IN IS NULL AND WHEELS_ON IS NULL
        AND ARRIVAL_TIME IS NULL
        AND DIVERTED = 1;
/* Conclusion: Upon deeper analysis, all 2629 entries correspond to diverted flights 1, 
indicating that these flights did not follow a standard arrival sequence but it is not NULL for all diverted flights.
*/

-- Count of diverted flights with NULL values per destination airport

CREATE TEMPORARY TABLE diverted_flights_temp AS
SELECT
    FLIGHT_NUMBER,
    AIRLINE,
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    TAXI_IN,
    ARRIVAL_TIME,
    WHEELS_ON
FROM flights
WHERE DIVERTED = 1;


-- Check Airports with High Null Count Among Diverted Flights
SELECT 
    DESTINATION_AIRPORT,
    COUNT(*) AS diverted_flights_with_missing_vals
FROM
    diverted_flights_temp
WHERE
    TAXI_IN IS NULL
GROUP BY DESTINATION_AIRPORT
ORDER BY diverted_flights_with_missing_vals DESC;

-- Origin Airport
SELECT 
    ORIGIN_AIRPORT,
    COUNT(*) AS diverted_flights_with_missing_vals
FROM
    diverted_flights_temp
WHERE
    TAXI_IN IS NULL
GROUP BY ORIGIN_AIRPORT
ORDER BY diverted_flights_with_missing_vals DESC;


-- Check Airlines with High Null Count Among Diverted Flights
SELECT 
    AIRLINE, COUNT(*) AS missing_arrival_fields
FROM
    diverted_flights_temp
WHERE
    (TAXI_IN IS NULL OR ARRIVAL_TIME IS NULL
        OR WHEELS_ON IS NULL)
GROUP BY AIRLINE
ORDER BY missing_arrival_fields DESC;


-- Handling NULLS:
UPDATE flights 
SET 
    TAXI_IN = COALESCE(TAXI_IN, - 1),
    ARRIVAL_TIME = COALESCE(ARRIVAL_TIME, - 1),
    WHEELS_ON = COALESCE(WHEELS_ON, - 1),
    ELAPSED_TIME = COALESCE(ELAPSED_TIME, - 1),
    AIR_TIME = COALESCE(AIR_TIME, - 1)
WHERE
    DIVERTED = 1;

--  Delay Reason Columns: All Nulls (46,65,756 nulls)
-- Set all delay-related NULLs to 0 for cancelled flights
UPDATE flights 
SET 
    DEPARTURE_TIME = 0,
    DEPARTURE_DELAY = 0,
    ARRIVAL_DELAY = 0,
    AIR_SYSTEM_DELAY = 0,
    SECURITY_DELAY = 0,
    AIRLINE_DELAY = 0,
    LATE_AIRCRAFT_DELAY = 0,
    WEATHER_DELAY = 0
WHERE
    CANCELLED = 1
        AND (DEPARTURE_TIME IS NULL
        OR DEPARTURE_DELAY IS NULL
        OR ARRIVAL_DELAY IS NULL
        OR AIR_SYSTEM_DELAY IS NULL
        OR SECURITY_DELAY IS NULL
        OR AIRLINE_DELAY IS NULL
        OR LATE_AIRCRAFT_DELAY IS NULL
        OR WEATHER_DELAY IS NULL);

-- Check if ARRIVAL_DELAY > 15 and all delay reasons are still NULL
SELECT 
    COUNT(*)
FROM
    flights
WHERE
    ARRIVAL_DELAY > 15
        AND AIR_SYSTEM_DELAY IS NULL
        AND SECURITY_DELAY IS NULL
        AND AIRLINE_DELAY IS NULL
        AND LATE_AIRCRAFT_DELAY IS NULL
        AND WEATHER_DELAY IS NULL;
/* Only flights with no significant delay(<15 min or cancelled/diverted ones) have NULL delay reasons.
Flights with more than 15 mins arrival delay have atleast 1 value across AIR_SYSTEM_DELAY, SECURITY_DELAY, AIRLINE_DELAY, LATE_AIRCRAFT_DELAY, WEATHER_DELAY.
*/
-- Investigate if there is cancellation reason but there is no cancellation reason
SELECT COUNT(*)
FROM flights
WHERE CANCELLED = 1 AND CANCELLATION_REASON IS NULL;

/** There is Cancellation reason(No Nulls) for all cancelled flights. So for all NULL we can replace it with -1**/
UPDATE flights 
SET 
    CANCELLATION_REASON = IFNULL(CANCELLATION_REASON, '-1'),
    AIR_SYSTEM_DELAY = IFNULL(AIR_SYSTEM_DELAY, 0),
    WEATHER_DELAY = IFNULL(WEATHER_DELAY, 0),
    SECURITY_DELAY = IFNULL(SECURITY_DELAY, 0),
    LATE_AIRCRAFT_DELAY = IFNULL(LATE_AIRCRAFT_DELAY, 0),
    AIRLINE_DELAY = IFNULL(AIRLINE_DELAY, 0)
WHERE
    CANCELLATION_REASON IS NULL
        OR AIR_SYSTEM_DELAY IS NULL
        OR WEATHER_DELAY IS NULL
        OR SECURITY_DELAY IS NULL
        OR LATE_AIRCRAFT_DELAY IS NULL
        OR AIRLINE_DELAY IS NULL;
        
-- Data Enrichment

ALTER TABLE flights
ADD COLUMN ARRIVAL_DATETIME DATETIME NULL,
ADD COLUMN ACTUAL_ARRIVAL_DATETIME DATETIME NULL,
ADD COLUMN SCHEDULED_ARRIVAL_DATETIME DATETIME NULL;


UPDATE flights
SET
  FLIGHT_DATE = STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d'),

  SCHEDULED_DEPARTURE_DATETIME = STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
                                  + INTERVAL (SCHEDULED_DEPARTURE DIV 100) HOUR
                                  + INTERVAL (SCHEDULED_DEPARTURE % 100) MINUTE,

  ACTUAL_DEPARTURE_DATETIME = CASE
    WHEN DEPARTURE_TIME IS NULL THEN NULL
    WHEN DEPARTURE_DELAY < 0 AND (SCHEDULED_DEPARTURE + DEPARTURE_DELAY = DEPARTURE_TIME) THEN
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
        + INTERVAL (DEPARTURE_TIME DIV 100) HOUR
        + INTERVAL (DEPARTURE_TIME % 100) MINUTE
    WHEN SCHEDULED_DEPARTURE > DEPARTURE_TIME THEN
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d') + INTERVAL 1 DAY
        + INTERVAL (DEPARTURE_TIME DIV 100) HOUR
        + INTERVAL (DEPARTURE_TIME % 100) MINUTE
    WHEN SCHEDULED_DEPARTURE < DEPARTURE_TIME THEN
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d') - INTERVAL 1 DAY
        + INTERVAL (DEPARTURE_TIME DIV 100) HOUR
        + INTERVAL (DEPARTURE_TIME % 100) MINUTE
    ELSE
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
        + INTERVAL (DEPARTURE_TIME DIV 100) HOUR
        + INTERVAL (DEPARTURE_TIME % 100) MINUTE
  END,
  SCHEDULED_ARRIVAL_DATETIME = CASE
    WHEN ARRIVAL_TIME IS NULL THEN NULL
    WHEN ARRIVAL_DELAY < 0 AND (SCHEDULED_ARRIVAL + ARRIVAL_DELAY = ARRIVAL_TIME) THEN
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
        + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
        + INTERVAL (ARRIVAL_TIME % 100) MINUTE
    WHEN SCHEDULED_ARRIVAL > ARRIVAL_TIME THEN
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d') + INTERVAL 1 DAY
        + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
        + INTERVAL (ARRIVAL_TIME % 100) MINUTE
    WHEN SCHEDULED_ARRIVAL < ARRIVAL_TIME THEN
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d') - INTERVAL 1 DAY
        + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
        + INTERVAL (ARRIVAL_TIME % 100) MINUTE
    ELSE
        STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
        + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
        + INTERVAL (ARRIVAL_TIME % 100) MINUTE
END,
  WHEELS_OFF_DATETIME = CASE
    WHEN WHEELS_OFF IS NULL THEN NULL
    ELSE
      STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
      + INTERVAL (WHEELS_OFF DIV 100) HOUR
      + INTERVAL (WHEELS_OFF % 100) MINUTE
  END,

  WHEELS_ON_DATETIME = CASE
    WHEN WHEELS_ON IS NULL THEN NULL
    WHEN WHEELS_ON < WHEELS_OFF THEN
      STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d') + INTERVAL 1 DAY
      + INTERVAL (WHEELS_ON DIV 100) HOUR
      + INTERVAL (WHEELS_ON % 100) MINUTE
    ELSE
      STR_TO_DATE(CONCAT(YEAR, '-', LPAD(MONTH, 2, '0'), '-', LPAD(DAY, 2, '0')), '%Y-%m-%d')
      + INTERVAL (WHEELS_ON DIV 100) HOUR
      + INTERVAL (WHEELS_ON % 100) MINUTE
  END,
  
	ARRIVAL_DATETIME = CASE
        WHEN ARRIVAL_TIME IS NULL THEN NULL
        WHEN ARRIVAL_TIME < WHEELS_ON THEN 
            DATE(WHEELS_ON_DATETIME) + INTERVAL 1 DAY
            + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
            + INTERVAL (ARRIVAL_TIME % 100) MINUTE
        ELSE
            DATE(WHEELS_ON_DATETIME)
            + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
            + INTERVAL (ARRIVAL_TIME % 100) MINUTE
    END,

    TAXI_IN_DATETIME = CASE
        WHEN TAXI_IN IS NULL OR ARRIVAL_DATETIME IS NULL THEN NULL
        WHEN TAXI_IN < ARRIVAL_TIME THEN
            DATE(ARRIVAL_DATETIME)
            + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
            + INTERVAL (ARRIVAL_TIME % 100) MINUTE
            + INTERVAL 1 DAY
        ELSE
            DATE(ARRIVAL_DATETIME)
            + INTERVAL (ARRIVAL_TIME DIV 100) HOUR
            + INTERVAL (ARRIVAL_TIME % 100) MINUTE
    END,

    TAXI_OUT_DATETIME = CASE
        WHEN TAXI_OUT IS NULL OR ACTUAL_DEPARTURE_DATETIME IS NULL THEN NULL
        WHEN TAXI_OUT < DEPARTURE_TIME THEN
            DATE(ACTUAL_DEPARTURE_DATETIME)
            + INTERVAL (DEPARTURE_TIME DIV 100) HOUR
            + INTERVAL (DEPARTURE_TIME % 100) MINUTE
            - INTERVAL 1 DAY
        ELSE
            DATE(ACTUAL_DEPARTURE_DATETIME)
            + INTERVAL (DEPARTURE_TIME DIV 100) HOUR
            + INTERVAL (DEPARTURE_TIME % 100) MINUTE
    END;

-- 3) Handle NULLs in delay-related and cancellation columns

UPDATE flights 
SET 
    AIR_SYSTEM_DELAY = IFNULL(AIR_SYSTEM_DELAY, 0),
    SECURITY_DELAY = IFNULL(SECURITY_DELAY, 0),
    AIRLINE_DELAY = IFNULL(AIRLINE_DELAY, 0),
    LATE_AIRCRAFT_DELAY = IFNULL(LATE_AIRCRAFT_DELAY, 0),
    WEATHER_DELAY = IFNULL(WEATHER_DELAY, 0);

UPDATE flights
SET 
	WHEELS_OFF_DATETIME = '1900-01-01 00:00:00',
	WHEELS_ON_DATETIME = '1900-01-01 00:00:00',
	ACTUAL_DEPARTURE_DATETIME = '1900-01-01 00:00:00',
	ARRIVAL_TIME = 0,
	ARRIVAL_DATETIME = '1900-01-01 00:00:00';

 -- 4) A. Cancellation Reason Description
ALTER TABLE flights ADD COLUMN CANCELLATION_REASON_DESC VARCHAR(100);
UPDATE flights 
SET 
    CANCELLATION_REASON_DESC = CASE
        WHEN CANCELLATION_REASON = 'A' THEN 'Carrier'
        WHEN CANCELLATION_REASON = 'B' THEN 'Weather'
        WHEN CANCELLATION_REASON = 'C' THEN 'NAS'
        WHEN CANCELLATION_REASON = 'D' THEN 'Security'
        ELSE 'Not Cancelled'
    END;


-- 5) 
CREATE OR REPLACE VIEW flight_analysis_view AS
SELECT 
    f.`YEAR`,
    f.`MONTH`,
    f.`DAY`,
    f.`DAY_OF_WEEK`,
    f.`AIRLINE`,
    al.`AIRLINE` AS `AIRLINE_NAME`,
    f.`FLIGHT_NUMBER`,
    f.`ORIGIN_AIRPORT`,
    ao.`AIRPORT` AS `ORIGIN_AIRPORT_NAME`,
    ao.`CITY` AS `ORIGIN_CITY`,
    ao.`STATE` AS `ORIGIN_STATE`,
    ao.`COUNTRY` AS `ORIGIN_COUNTRY`,
    ao.`LATITUDE` AS `ORIGIN_LAT`,
    ao.`LONGITUDE` AS `ORIGIN_LONG`,
    f.`DESTINATION_AIRPORT`,
    ad.`AIRPORT` AS `DEST_AIRPORT_NAME`,
    ad.`CITY` AS `DEST_CITY`,
    ad.`STATE` AS `DEST_STATE`,
    ad.`COUNTRY` AS `DEST_COUNTRY`,
    ad.`LATITUDE` AS `DEST_LAT`,
    ad.`LONGITUDE` AS `DEST_LONG`,
    f.`SCHEDULED_DEPARTURE`,
    f.`DEPARTURE_TIME`,
    f.`DEPARTURE_DELAY`,
    f.`TAXI_OUT`,
    f.`WHEELS_OFF`,
    f.`SCHEDULED_TIME`,
    f.`ELAPSED_TIME`,
    f.`AIR_TIME`,
    f.`DISTANCE`,
    f.`WHEELS_ON`,
    f.`TAXI_IN`,
    f.`SCHEDULED_ARRIVAL`,
    f.`ARRIVAL_TIME`,
    f.`ARRIVAL_DELAY`,
    f.`DIVERTED`,
    f.`CANCELLED`,
    f.`CANCELLATION_REASON`,    
    f.`CANCELLATION_REASON_DESC`,
    f.`AIR_SYSTEM_DELAY`,
    f.`SECURITY_DELAY`,
    f.`AIRLINE_DELAY`,
    f.`LATE_AIRCRAFT_DELAY`,
    f.`WEATHER_DELAY`,
    f.`FLIGHT_DATE`,
    f.`SCHEDULED_DEPARTURE_DATETIME`,
	f.`WHEELS_OFF_DATETIME`,
    f.`WHEELS_ON_DATETIME`,
    f.`ACTUAL_DEPARTURE_DATETIME`,
    f.`ARRIVAL_DATETIME`,
    f.`SCHEDULED_ARRIVAL_DATETIME`
FROM
    `flights` f
JOIN
    `airlines` al ON f.`AIRLINE` = al.`IATA_CODE`
JOIN
    `airports` ao ON f.`ORIGIN_AIRPORT` = ao.`IATA_CODE`
JOIN
    `airports` ad ON f.`DESTINATION_AIRPORT` = ad.`IATA_CODE`;