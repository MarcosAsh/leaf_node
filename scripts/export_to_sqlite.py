#!/usr/bin/env python3
"""
scripts/export_to_sqlite.py
Export PostgreSQL plant care data to a bundled SQLite database for the iOS app.

This script reads schema.sql and seed.sql, translates them to SQLite-compatible SQL,
and creates a standalone .sqlite file that can be bundled with the iOS app.

Usage:
    python scripts/export_to_sqlite.py
    python scripts/export_to_sqlite.py --output ios/LeafNode/LeafNode/Resources/plantcare.sqlite
"""

import argparse
import os
import re
import sqlite3
from pathlib import Path


def pg_to_sqlite_schema(schema_sql: str) -> list[str]:
    """Convert PostgreSQL schema SQL to SQLite-compatible statements."""
    # Remove PostgreSQL-specific extensions
    schema_sql = re.sub(r"CREATE EXTENSION.*?;", "", schema_sql)

    # Remove PostgreSQL functions, triggers, and views (we'll handle views separately)
    schema_sql = re.sub(
        r"CREATE OR REPLACE FUNCTION.*?\$\$\s*LANGUAGE\s+plpgsql;",
        "",
        schema_sql,
        flags=re.DOTALL,
    )
    schema_sql = re.sub(r"CREATE TRIGGER.*?;", "", schema_sql)
    schema_sql = re.sub(r"CREATE VIEW.*?;", "", schema_sql, flags=re.DOTALL)

    # Remove PostgreSQL-specific index types
    schema_sql = re.sub(r"USING gin\([^)]+\)", "", schema_sql)

    # Replace UUID type with TEXT
    schema_sql = schema_sql.replace("UUID", "TEXT")

    # Replace uuid_generate_v4() - SQLite doesn't have it, we'll provide values
    schema_sql = re.sub(
        r"DEFAULT uuid_generate_v4\(\)", "", schema_sql
    )

    # Replace VARCHAR(n) with TEXT (SQLite doesn't enforce length)
    schema_sql = re.sub(r"VARCHAR\(\d+\)", "TEXT", schema_sql)

    # Replace DECIMAL(n,m) with REAL
    schema_sql = re.sub(r"DECIMAL\(\d+,\d+\)", "REAL", schema_sql)

    # Replace TIMESTAMP with TEXT
    schema_sql = schema_sql.replace("TIMESTAMP", "TEXT")

    # Replace NOW() with CURRENT_TIMESTAMP
    schema_sql = schema_sql.replace("NOW()", "CURRENT_TIMESTAMP")

    # Replace TEXT[] arrays with TEXT (store as JSON arrays)
    schema_sql = re.sub(r"TEXT\[\]", "TEXT", schema_sql)

    # Replace BOOLEAN with INTEGER
    schema_sql = schema_sql.replace("BOOLEAN", "INTEGER")
    schema_sql = schema_sql.replace("DEFAULT TRUE", "DEFAULT 1")
    schema_sql = schema_sql.replace("DEFAULT FALSE", "DEFAULT 0")

    # Remove CHECK constraints with IN clauses (SQLite supports them but keep it simple)
    # Actually SQLite supports CHECK, so keep them

    # Extract individual CREATE TABLE and CREATE INDEX statements
    statements = []
    for match in re.finditer(
        r"(CREATE TABLE.*?;|CREATE INDEX.*?;)", schema_sql, re.DOTALL
    ):
        stmt = match.group(1).strip()
        # Clean up extra whitespace
        stmt = re.sub(r"\n\s*\n", "\n", stmt)
        statements.append(stmt)

    return statements


def pg_to_sqlite_seed(seed_sql: str) -> list[str]:
    """Convert PostgreSQL seed SQL to SQLite-compatible INSERT statements."""
    # Replace ARRAY[...] with JSON array strings
    def replace_array(match):
        content = match.group(1)
        # Parse the array items
        items = re.findall(r"'([^']*)'", content)
        import json
        return "'" + json.dumps(items) + "'"

    seed_sql = re.sub(r"ARRAY\[(.*?)\]", replace_array, seed_sql)

    # Replace TRUE/FALSE with 1/0
    seed_sql = re.sub(r"\bTRUE\b", "1", seed_sql)
    seed_sql = re.sub(r"\bFALSE\b", "0", seed_sql)

    # Replace NULL that might be in arrays
    seed_sql = seed_sql.replace("ARRAY[]", "'[]'")

    # Extract INSERT statements
    statements = []
    for match in re.finditer(r"(INSERT INTO.*?;)", seed_sql, re.DOTALL):
        stmt = match.group(1).strip()
        statements.append(stmt)

    return statements


def create_views() -> list[str]:
    """Create SQLite-compatible views."""
    return [
        """CREATE VIEW IF NOT EXISTS plants_view AS
SELECT
    p.id,
    p.scientific_name,
    pn.name AS common_name,
    p.category,
    p.difficulty,
    w.frequency AS water_frequency,
    l.ideal AS light_needs,
    t.ideal_min_c,
    t.ideal_max_c,
    t.frost_hardy
FROM plants p
LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = 1 AND pn.language = 'en'
LEFT JOIN watering_info w ON p.id = w.plant_id
LEFT JOIN light_info l ON p.id = l.plant_id
LEFT JOIN temperature_info t ON p.id = t.plant_id""",
        """CREATE VIEW IF NOT EXISTS classification_result AS
SELECT
    m.model_label,
    p.id AS plant_id,
    pn.name AS plant_name,
    d.id AS disease_id,
    d.common_name AS disease_name,
    m.is_healthy,
    d.type AS disease_type
FROM model_disease_mapping m
LEFT JOIN plants p ON m.plant_id = p.id
LEFT JOIN plant_names pn ON p.id = pn.plant_id AND pn.is_primary = 1 AND pn.language = 'en'
LEFT JOIN diseases d ON m.disease_id = d.id""",
    ]


def main():
    parser = argparse.ArgumentParser(description="Export plant care data to SQLite")
    parser.add_argument(
        "--output",
        type=str,
        default="ios/LeafNode/LeafNode/Resources/plantcare.sqlite",
        help="Output SQLite file path",
    )
    parser.add_argument(
        "--schema",
        type=str,
        default="database/schema.sql",
        help="Path to PostgreSQL schema file",
    )
    parser.add_argument(
        "--seed",
        type=str,
        default="database/seed.sql",
        help="Path to PostgreSQL seed file",
    )
    args = parser.parse_args()

    project_root = Path(__file__).parent.parent
    schema_path = project_root / args.schema
    seed_path = project_root / args.seed
    output_path = project_root / args.output

    # Read SQL files
    print(f"Reading schema: {schema_path}")
    schema_sql = schema_path.read_text()

    print(f"Reading seed data: {seed_path}")
    seed_sql = seed_path.read_text()

    # Convert to SQLite
    print("Converting schema to SQLite...")
    schema_stmts = pg_to_sqlite_schema(schema_sql)

    print("Converting seed data to SQLite...")
    seed_stmts = pg_to_sqlite_seed(seed_sql)

    view_stmts = create_views()

    # Create output directory
    output_path.parent.mkdir(parents=True, exist_ok=True)

    # Remove existing file
    if output_path.exists():
        output_path.unlink()

    # Create SQLite database
    print(f"Creating SQLite database: {output_path}")
    conn = sqlite3.connect(str(output_path))
    cursor = conn.cursor()

    # Enable WAL mode for better read performance
    cursor.execute("PRAGMA journal_mode=WAL")

    # Create tables
    for stmt in schema_stmts:
        try:
            cursor.execute(stmt)
        except sqlite3.Error as e:
            print(f"Warning (schema): {e}")
            print(f"  Statement: {stmt[:100]}...")

    # Insert seed data
    for stmt in seed_stmts:
        try:
            cursor.execute(stmt)
        except sqlite3.Error as e:
            print(f"Warning (seed): {e}")
            print(f"  Statement: {stmt[:100]}...")

    # Create views
    for stmt in view_stmts:
        try:
            cursor.execute(stmt)
        except sqlite3.Error as e:
            print(f"Warning (view): {e}")
            print(f"  Statement: {stmt[:100]}...")

    conn.commit()

    # Print summary
    cursor.execute("SELECT COUNT(*) FROM plants")
    plant_count = cursor.fetchone()[0]
    cursor.execute("SELECT COUNT(*) FROM diseases")
    disease_count = cursor.fetchone()[0]
    cursor.execute("SELECT COUNT(*) FROM model_disease_mapping")
    mapping_count = cursor.fetchone()[0]

    print(f"\nDatabase created successfully!")
    print(f"  Plants: {plant_count}")
    print(f"  Diseases: {disease_count}")
    print(f"  Model mappings: {mapping_count}")
    print(f"  File size: {output_path.stat().st_size / 1024:.1f} KB")
    print(f"\nOutput: {output_path}")

    conn.close()


if __name__ == "__main__":
    main()
