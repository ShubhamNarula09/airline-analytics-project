import os
import math
import time
import logging
import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.exc import SQLAlchemyError

# -------------------------------------------
# CONFIG SWITCH
# -------------------------------------------
USE_LOCAL = True  # Set False to use remote DB

if USE_LOCAL:
    from config.db_config_local import DB_CONFIG
else:
    from config.db_config import DB_CONFIG

# -------------------------------------------
# LOGGING SETUP
# -------------------------------------------
os.makedirs("logs", exist_ok=True)

logging.basicConfig(
    filename="logs/upload_and_update.log",
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s"
)

# -------------------------------------------
# FILES TO UPLOAD
# -------------------------------------------

UPLOADS = {
    "data/flights.csv": "flights",
    "data/airports.csv": "airports",
    "data/airlines.csv": "airlines"
}

# -------------------------------------------
# BATCH UPDATE CONFIG
# -------------------------------------------
TABLE_NAME = "flights"
BATCH_SIZE = 10000

UPDATE_CONFIG = {
    "CANCELLATION_REASON": "'-1'",
    "AIR_SYSTEM_DELAY": "0",
    "WEATHER_DELAY": "0",
    "SECURITY_DELAY": "0",
    "LATE_AIRCRAFT_DELAY": "0",
    "AIRLINE_DELAY": "0"
}

# -------------------------------------------
# DB ENGINE
# -------------------------------------------
def get_engine():
    # If using SSL in remote config
    connect_args = {}
    if "ssl_ca_path" in DB_CONFIG and DB_CONFIG["ssl_ca_path"]:
        connect_args["ssl"] = {"ca": DB_CONFIG["ssl_ca_path"]}

    return create_engine(
        f"mysql+pymysql://{DB_CONFIG['username']}:{DB_CONFIG['password']}@"
        f"{DB_CONFIG['host']}:{DB_CONFIG['port']}/{DB_CONFIG['database']}",
        connect_args=connect_args
    )

# -------------------------------------------
# CSV UPLOAD
# -------------------------------------------
def upload_csv(csv_path, table_name, engine):
    try:
        df = pd.read_csv(csv_path)
        df.to_sql(name=table_name, con=engine, if_exists='append', index=False)
        logging.info(f"Uploaded {os.path.basename(csv_path)} to `{table_name}` successfully.")
    except Exception as e:
        logging.error(f"❌ Error uploading {csv_path} to {table_name}: {e}")

# -------------------------------------------
# BATCH UPDATE
# -------------------------------------------
def update_column_in_batches(engine, column_name, new_value):
    logging.info(f"Updating column: {column_name}")
    try:
        with engine.begin() as conn:
            count_query = text(f"SELECT COUNT(*) FROM {TABLE_NAME} WHERE {column_name} IS NULL")
            total_nulls = conn.execute(count_query).scalar()
            total_batches = math.ceil(total_nulls / BATCH_SIZE)

        if total_nulls == 0:
            logging.info(f"No NULLs found in {column_name}")
            return

        logging.info(f"{column_name}: {total_nulls} NULLs to update in {total_batches} batches.")

        for batch_num in range(total_batches):
            start_time = time.time()
            with engine.begin() as conn:
                update_query = text(f"""
                    UPDATE {TABLE_NAME}
                    SET {column_name} = {new_value}
                    WHERE {column_name} IS NULL
                    LIMIT {BATCH_SIZE}
                """)
                conn.execute(update_query)
            logging.info(f"{column_name} | Batch {batch_num + 1}/{total_batches} completed in {time.time() - start_time:.2f}s")

    except SQLAlchemyError as e:
        logging.error(f"Error updating {column_name}: {e}")

# -------------------------------------------
# MAIN EXECUTION
# -------------------------------------------
if __name__ == "__main__":
    engine = get_engine()

    # 1️ Upload CSV files
    for file_path, table in UPLOADS.items():
        upload_csv(file_path, table, engine)

    # 2️ Run batch updates
    for col, val in UPDATE_CONFIG.items():
        update_column_in_batches(engine, col, val)

    logging.info("All uploads and updates completed successfully.")
