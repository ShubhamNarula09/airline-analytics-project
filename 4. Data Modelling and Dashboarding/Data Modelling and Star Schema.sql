USE airline_flight_performance;

-- Origin Airport Dimension

IF OBJECT_ID('airline_flight_performance.dimOriginAirport', 'U') IS NULL
BEGIN
    SELECT DISTINCT
        f.ORIGIN_AIRPORT AS AirportCode,
        ao.AIRPORT AS AirportName,
        ao.CITY AS City,
        ao.STATE AS State,
        ao.COUNTRY AS Country,
        ao.LATITUDE AS Latitude,
        ao.LONGITUDE AS Longitude
    INTO airline_flight_performance.dimOriginAirport
    FROM airline_flight_performance.flights AS f
    INNER JOIN airline_flight_performance.airports AS ao
        ON f.ORIGIN_AIRPORT = ao.IATA_CODE;
END;

-- Destination Airport Dimension
IF OBJECT_ID('airline_flight_performance.dimDestinationAirport', 'U') IS NULL
BEGIN
    SELECT DISTINCT
        f.ORIGIN_AIRPORT AS AirportCode,
        ad.AIRPORT AS AirportName,
        ad.CITY AS City,
        ad.STATE AS State,
        ad.COUNTRY AS Country,
        ad.LATITUDE AS Latitude,
        ad.LONGITUDE AS Longitude
    INTO airline_flight_performance.dimDestinationAirport
    FROM airline_flight_performance.flights AS f
	INNER JOIN
    airline_flight_performance.airports ad ON f.DESTINATION_AIRPORT= ad.IATA_CODE;
END;

CREATE INDEX idx_dimOriginAirport_code ON airline_flight_performance.dimOriginAirport(AirportCode);
CREATE INDEX idx_dimDestinationAirport_code ON airline_flight_performance.dimDestinationAirport(AirportCode);



-- Create table if it does not exist
IF OBJECT_ID('airline_flight_performance.dimDelayReason', 'U') IS NULL
BEGIN
    CREATE TABLE airline_flight_performance.dimDelayReason (
        DelayCode VARCHAR(32) PRIMARY KEY,
        DelayName VARCHAR(128),
        DelayCategory VARCHAR(64)
    );
END

-- Insert values, avoiding duplicates
INSERT INTO airline_flight_performance.dimDelayReason (DelayCode, DelayName, DelayCategory)
SELECT v.DelayCode, v.DelayName, v.DelayCategory
FROM (VALUES
    ('WEATHER', 'Weather Delay', 'External'),
    ('AIRLINE', 'Airline Delay', 'Airline'),
    ('LATE_AIRCRAFT', 'Late Aircraft', 'Aircraft'),
    ('SECURITY', 'Security Delay', 'Security'),
    ('AIR_SYSTEM', 'Air System Delay', 'ATC/System')
) AS v(DelayCode, DelayName, DelayCategory)
WHERE NOT EXISTS (
    SELECT 1 
    FROM airline_flight_performance.dimDelayReason d 
    WHERE d.DelayCode = v.DelayCode
);


-- Create table if it does not exist
IF OBJECT_ID('airline_flight_performance.dimCancellationReason', 'U') IS NULL
BEGIN
    CREATE TABLE airline_flight_performance.dimCancellationReason (
        CancelCode VARCHAR(32) PRIMARY KEY,
        CancelName VARCHAR(128)
    );
END

-- Insert values, avoiding duplicates
INSERT INTO airline_flight_performance.dimCancellationReason (CancelCode, CancelName)
SELECT v.CancelCode, v.CancelName
FROM (VALUES
    ('A', 'Carrier'),
    ('B', 'Weather'),
    ('C', 'NAS'),
    ('D', 'Security'),
    ('-1', 'Not cancelled')
) AS v(CancelCode, CancelName)
WHERE NOT EXISTS (
    SELECT 1
    FROM airline_flight_performance.dimCancellationReason d
    WHERE d.CancelCode = v.CancelCode
);


-- CREATE TABLE IF NOT EXISTS agg_monthly_airline_kpis AS
IF OBJECT_ID('airline_flight_performance.agg_monthly_airline_kpis', 'U') IS NULL
BEGIN
    SELECT
        AIRLINE AS AirlineCode,
        YEAR(FLIGHT_DATE) AS Year,
        MONTH(FLIGHT_DATE) AS Month,
        COUNT(*) AS TotalFlights,
        SUM(CASE WHEN CANCELLED = 1 THEN 1 ELSE 0 END) AS CancelledFlights,
        SUM(CASE WHEN DIVERTED = 1 THEN 1 ELSE 0 END) AS DivertedFlights,
        SUM(CASE WHEN ARRIVAL_DELAY <= 15 THEN 1 ELSE 0 END) AS OnTimeArrivals,
        AVG(CASE WHEN ARRIVAL_DELAY > 0 THEN CAST(ARRIVAL_DELAY AS FLOAT) END) AS AvgArrivalDelay_Delayed,
        AVG(CASE WHEN DEPARTURE_DELAY > 0 THEN CAST(DEPARTURE_DELAY AS FLOAT) END) AS AvgDepartureDelay_Delayed,
        SUM(ISNULL(ARRIVAL_DELAY,0)) AS TotalArrivalDelay,
        SUM(ISNULL(DEPARTURE_DELAY,0)) AS TotalDepartureDelay,
		SUM(CASE WHEN DEPARTURE_DELAY > 0 THEN 1 ELSE 0 END) AS DepartureDelayedCount,

        -- Delay components
        SUM(ISNULL(WEATHER_DELAY,0)) AS TotalWeatherDelay,
        SUM(ISNULL(AIR_SYSTEM_DELAY,0)) AS TotalAirSystemDelay,
        SUM(ISNULL(LATE_AIRCRAFT_DELAY,0)) AS TotalLateAircraftDelay,
        SUM(ISNULL(SECURITY_DELAY,0)) AS TotalSecurityDelay,
        SUM(ISNULL(AIRLINE_DELAY,0)) AS TotalAirlineDelay,

        -- NEW: total delay minutes (sum of components)
        SUM(
            ISNULL(WEATHER_DELAY,0) +
            ISNULL(AIR_SYSTEM_DELAY,0) +
            ISNULL(LATE_AIRCRAFT_DELAY,0) +
            ISNULL(SECURITY_DELAY,0) +
            ISNULL(AIRLINE_DELAY,0)
        ) AS TotalDelayMinutes

    INTO airline_flight_performance.agg_monthly_airline_kpis
    FROM airline_flight_performance.flights
    GROUP BY
        AIRLINE,
        YEAR(FLIGHT_DATE),
        MONTH(FLIGHT_DATE);
END;

CREATE INDEX idx_agg_airline_year_month ON airline_flight_performance.agg_monthly_airline_kpis(AirlineCode, Year, Month);


-- Montly Airport KPIs
-- =========================
-- Monthly Airport Departure KPIs
-- =========================
IF OBJECT_ID('airline_flight_performance.agg_monthly_airport_kpis', 'U') IS NULL
BEGIN
    SELECT
        ORIGIN_AIRPORT AS AirportCode,
        YEAR(FLIGHT_DATE) AS Year,
        MONTH(FLIGHT_DATE) AS Month,
        COUNT(*) AS Departures,
        AVG(CASE WHEN DEPARTURE_DELAY > 0 THEN CAST(DEPARTURE_DELAY AS FLOAT) END) AS AvgDepartureDelay_Delayed,
        AVG(CAST(TAXI_OUT AS FLOAT)) AS AvgTaxiOut,
        SUM(CASE WHEN CANCELLED = 1 THEN 1 ELSE 0 END) AS CancelledDepartures
    INTO airline_flight_performance.agg_monthly_airport_kpis
    FROM airline_flight_performance.flights
    GROUP BY
        ORIGIN_AIRPORT,
        YEAR(FLIGHT_DATE),
        MONTH(FLIGHT_DATE);
END;

CREATE INDEX idx_agg_airport_year_month ON airline_flight_performance.agg_monthly_airport_kpis(AirportCode, Year, Month);

-- =========================
-- Monthly Airport Arrival KPIs
-- =========================
IF OBJECT_ID('airline_flight_performance.agg_monthly_airport_arrival_kpis', 'U') IS NULL
BEGIN
    SELECT
        DESTINATION_AIRPORT AS AirportCode,
        YEAR(FLIGHT_DATE) AS Year,
        MONTH(FLIGHT_DATE) AS Month,
        COUNT(*) AS Arrivals,
        AVG(CASE WHEN ARRIVAL_DELAY > 0 THEN CAST(ARRIVAL_DELAY AS FLOAT) END) AS AvgArrivalDelay_Delayed,
        AVG(CAST(TAXI_IN AS FLOAT)) AS AvgTaxiIn,
        SUM(CASE WHEN DIVERTED = 1 THEN 1 ELSE 0 END) AS DivertedArrivals
    INTO airline_flight_performance.agg_monthly_airport_arrival_kpis
    FROM airline_flight_performance.flights
    GROUP BY
        DESTINATION_AIRPORT,
        YEAR(FLIGHT_DATE),
        MONTH(FLIGHT_DATE);
END

CREATE INDEX idx_agg_airport__arrival_kpi_year_month ON airline_flight_performance.agg_monthly_airport_arrival_kpis(AirportCode, Year, Month);

-- Route Performance
IF OBJECT_ID('airline_flight_performance.agg_route_performance', 'U') IS NULL
BEGIN
    SELECT
        ORIGIN_AIRPORT AS OriginAirport,
        DESTINATION_AIRPORT AS DestAirport,
        DISTANCE,
        COUNT(*) AS TotalFlights,
        AVG(CASE WHEN ARRIVAL_DELAY > 0 THEN CAST(ARRIVAL_DELAY AS FLOAT) END) AS AvgArrivalDelay_Delayed,
        SUM(CASE WHEN CANCELLED = 1 THEN 1 ELSE 0 END) AS CancelledFlights,
        SUM(CASE WHEN DIVERTED = 1 THEN 1 ELSE 0 END) AS DivertedFlights
    INTO airline_flight_performance.agg_route_performance
    FROM airline_flight_performance.flights
    GROUP BY
        ORIGIN_AIRPORT,
        DESTINATION_AIRPORT,
        DISTANCE
    HAVING COUNT(*) > 100;
END;

-- Airline Delay Airline Monthly Contribution

IF OBJECT_ID('airline_flight_performance.agg_delay_contrib_airline_month', 'U') IS NULL
BEGIN
    SELECT
        AIRLINE AS AirlineCode,
        YEAR(FLIGHT_DATE) AS Year,
        MONTH(FLIGHT_DATE) AS Month,
        SUM(ARRIVAL_DELAY) AS TotalArrivalDelay,
        SUM(WEATHER_DELAY) AS SumWeather,
        SUM(AIR_SYSTEM_DELAY) AS SumAirSystem,
        SUM(SECURITY_DELAY) AS SumSecurity,
        SUM(LATE_AIRCRAFT_DELAY) AS SumLateAircraft,
        SUM(AIRLINE_DELAY) AS SumAirline
    INTO airline_flight_performance.agg_delay_contrib_airline_month
    FROM airline_flight_performance.flights
    WHERE ARRIVAL_DELAY > 0
    GROUP BY
        AIRLINE,
        YEAR(FLIGHT_DATE),
        MONTH(FLIGHT_DATE);
END;


-- Drop and recreate or use CREATE OR ALTER (SQL Server 2016 SP1+)
CREATE OR ALTER VIEW airline_flight_performance.vw_factFlights
AS
SELECT
    id,
    FLIGHT_DATE,
    AIRLINE,
    ORIGIN_AIRPORT,
    DESTINATION_AIRPORT,
    ARRIVAL_DELAY,
    DEPARTURE_DELAY,
    TAXI_IN,
    TAXI_OUT,
    CANCELLED,
	CANCELLATION_REASON,
    DIVERTED,
    WEATHER_DELAY,
    AIR_SYSTEM_DELAY,
    AIRLINE_DELAY,
    LATE_AIRCRAFT_DELAY,
    SECURITY_DELAY,

    -- Flags for aggregations
    CASE WHEN ARRIVAL_DELAY <= 15 THEN 1 ELSE 0 END AS IsOnTimeArrivalFlag,
    CASE WHEN ARRIVAL_DELAY > 0 THEN 1 ELSE 0 END AS IsArrivalDelayedFlag,
    CASE WHEN DEPARTURE_DELAY > 0 THEN 1 ELSE 0 END AS IsDepartureDelayedFlag,
    CASE WHEN CANCELLED = 1 THEN 1 ELSE 0 END AS IsCancelledFlag,
    CASE WHEN DIVERTED = 1 THEN 1 ELSE 0 END AS IsDivertedFlag,

    -- Numeric representation of arrival delay for safe sums
    CASE WHEN ARRIVAL_DELAY > 0 THEN ARRIVAL_DELAY ELSE 0 END AS ArrivalDelayPositive
FROM airline_flight_performance.flights;


-- Create hourly aggregated table for heatmap
IF OBJECT_ID('airline_flight_performance.agg_hourly_departure_delays', 'U') IS NULL
BEGIN
    SELECT
        DATEPART(HOUR, ACTUAL_DEPARTURE_DATETIME) AS HourOfDay,
        DATEPART(WEEKDAY, ACTUAL_DEPARTURE_DATETIME) AS DayOfWeek,  -- 1 = Sunday, 2 = Monday ... (depends on DATEFIRST setting)
        DATENAME(WEEKDAY, ACTUAL_DEPARTURE_DATETIME) AS DayName,    -- 'Monday', 'Tuesday', etc.
        COUNT(*) AS TotalFlights,
        SUM(CASE WHEN DEPARTURE_DELAY > 0 THEN 1 ELSE 0 END) AS DepartureDelayedCount,
        SUM(DEPARTURE_DELAY) AS TotalDepartureDelay,
        AVG(CASE WHEN DEPARTURE_DELAY > 0 THEN CAST(DEPARTURE_DELAY AS FLOAT) END) AS AvgDepartureDelay_Delayed
    INTO airline_flight_performance.agg_hourly_departure_delays
    FROM airline_flight_performance.flights
    GROUP BY
        DATEPART(HOUR, ACTUAL_DEPARTURE_DATETIME),
        DATEPART(WEEKDAY, ACTUAL_DEPARTURE_DATETIME),
        DATENAME(WEEKDAY, ACTUAL_DEPARTURE_DATETIME);
END
