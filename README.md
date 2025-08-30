# Airline Analytics Project

## Overview
This project analyzes U.S. domestic flight performance using SQL, Python, and Power BI.  
It includes:
- Data ingestion and schema setup
- Data cleaning and SQL transformations
- Exploratory data analysis
- Power BI dashboard and executive presentation

## Project Structure

## Project Structure
Project Setup and Data Ingestion
├── Config
│ ├── db_config.py
│ ├── db_config_local.py
│ └── pycache/
├── Data
│ ├── airlines.csv
│ ├── airports.csv
├── logs
│ └── upload_logs.txt
├── Scripts
│ ├── create_schema.sql
│ └── upload_data_to_DB.py

Data Cleaning and Ingestion in SQL
└── Data Cleaning.sql

Exploratory Data Analysis
└── Exploratory Data Analysis.sql

Data Modelling and Dashboarding
├── Data Modelling and Star Schema.sql
└── final project.pbix

Airline Performance.pptx
Report.docx

## How to Run

1. **Set up database configuration**  
   - Go to the `Config/` folder and create a file named `db_config_local.py`  
   - Add your local MySQL connection details in the following format:  
     ```python
     DB_CONFIG = {
         "username": "your_username",
         "password": "your_password",
         "host": "localhost",
         "port": 3306,
         "database": "airline_db"
     }
     ```

2. **Create the database schema**  
   - Run the script `Scripts/create_schema.sql` in your MySQL instance to set up required tables.

3. **Ingest the data**  
   - Run the Python script to upload CSV files into the database:  
     ```bash
     python Scripts/upload_data_to_DB.py
     ```

4. **Run data cleaning and transformations**  
   - Execute `Data Cleaning.sql` in MySQL to clean and standardize the dataset.

5. **Perform exploratory analysis**  
   - Run queries from `Exploratory Data Analysis.sql` to generate descriptive insights.

6. **Build and view dashboards**  
   - Open `final project.pbix` in Power BI to explore the dashboard with interactive visualizations.

7. **Review deliverables**  
   - Check `Airline Performance.pptx` for the executive presentation  
   - Review `Report.docx` for detailed project documentation

---