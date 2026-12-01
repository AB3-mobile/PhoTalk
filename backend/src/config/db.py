# MySQL DB 연결을 담당하는 파일이다.
# This file handles the MySQL database connection.

import mysql.connector
import os
from dotenv import load_dotenv

load_dotenv("src/parquet/.env")

# 분석용 DB 연결 객체 반환
def get_db_connection():
    conn = mysql.connector.connect(
        host=os.getenv("DB_HOST"),
        port=int(os.getenv("DB_PORT")),
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        database=os.getenv("DB_NAME")
    )
    return conn
