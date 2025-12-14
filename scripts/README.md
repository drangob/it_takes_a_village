# Scripts

Utility scripts for the project. All scripts use [uv](https://docs.astral.sh/uv/) for dependency management.

## Prerequisites

Install uv:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

## Available Scripts

### seed_uk_names.py

Fetches the top 2000 UK baby names (1000 boys + 1000 girls) from [The Economist's dataset](https://github.com/TheEconomist/the-economist-baby-names) and inserts them into the database.

**Usage:**

```bash
uv run scripts/seed_uk_names.py
```

**Configuration:**

Edit the `DB_CONFIG` dict in the script to point to your database:

```python
DB_CONFIG = {
    'dbname': 'it_takes_a_village_dev',
    'user': 'postgres',
    'password': 'postgres',
    'host': 'localhost',
    'port': '5432'
}
```

The script is idempotent - running it multiple times will skip names that already exist in the database, so you can safely rerun it as needed or adjust the number of top names imported.

