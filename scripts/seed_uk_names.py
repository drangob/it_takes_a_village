#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = [
#     "pandas",
#     "requests",
#     "psycopg2-binary",
# ]
# ///
"""
Fetches top UK baby names from The Economist's dataset and inserts them into the database.
Data source: https://github.com/TheEconomist/the-economist-baby-names
Usage: uv run scripts/seed_uk_names.py
"""

import requests
import psycopg2
import pandas as pd
from io import StringIO
from datetime import datetime
import uuid

# Database connection
DB_CONFIG = {
    'dbname': 'it_takes_a_village_dev',
    'user': 'postgres',
    'password': 'postgres',
    'host': 'localhost',
    'port': '5432'
}

# The Economist's UK baby names CSV
CSV_URL = 'https://raw.githubusercontent.com/TheEconomist/the-economist-baby-names/main/output-data/uk_baby_names.csv'

def fetch_and_parse():
    """Fetch CSV and return top 500 boys + 500 girls by popularity."""
    print("Fetching dataset from GitHub...")
    response = requests.get(CSV_URL)
    response.raise_for_status()
    print(f"Downloaded {len(response.content) / 1024:.1f} KB")
    
    df = pd.read_csv(StringIO(response.text))
    print(f"Total rows: {len(df):,}")
    
    # For each name+sex combo, keep only the latest year
    df_latest = df.loc[df.groupby(['name', 'sex'])['year'].idxmax()]
    print(f"After keeping latest year per name: {len(df_latest):,}")
    
    # Split by sex
    boys = df_latest[df_latest['sex'] == 'M'].copy()
    girls = df_latest[df_latest['sex'] == 'F'].copy()
    
    # Sort by percent_per_year (popularity) and take top 1000 each
    top_boys = boys.nlargest(1000, 'percent_per_year')[['name', 'percent_per_year']]
    top_girls = girls.nlargest(1000, 'percent_per_year')[['name', 'percent_per_year']]
    
    print(f"\nTop 5 boys: {list(top_boys['name'].head())}")
    print(f"Top 5 girls: {list(top_girls['name'].head())}")
    
    # Convert to list of (name, gender) tuples
    names = []
    for name in top_boys['name']:
        names.append((name.strip().title(), 'male'))
    for name in top_girls['name']:
        names.append((name.strip().title(), 'female'))
    
    return names

def insert_names(names):
    """Insert names into the database."""
    conn = psycopg2.connect(**DB_CONFIG)
    cur = conn.cursor()
    
    now = datetime.utcnow()
    inserted = 0
    skipped = 0
    
    for name, gender in names:
        try:
            cur.execute(
                """
                INSERT INTO names (id, name, gender, inserted_at, updated_at)
                VALUES (%s, %s, %s, %s, %s)
                ON CONFLICT (name, gender) DO NOTHING
                """,
                (str(uuid.uuid4()), name, gender, now, now)
            )
            if cur.rowcount > 0:
                inserted += 1
            else:
                skipped += 1
        except Exception as e:
            print(f"Error inserting {name}: {e}")
            skipped += 1
    
    conn.commit()
    cur.close()
    conn.close()
    
    return inserted, skipped

def main():
    print("🍼 UK Baby Names Seeder")
    print("Data: The Economist / ONS")
    print("=" * 40)
    
    names = fetch_and_parse()
    print(f"\nTotal names to insert: {len(names)}")
    
    print(f"\nConnecting to {DB_CONFIG['host']}:{DB_CONFIG['port']}...")
    inserted, skipped = insert_names(names)
    
    print(f"\n✅ Done! Inserted: {inserted}, Skipped (duplicates): {skipped}")

if __name__ == '__main__':
    main()
