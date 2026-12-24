"""Load sales and expenses from an Excel file into the database.

Usage (from backend/, with .env set up like for run.py):

    python import_shop_records.py records.xlsx --dry-run   # check only
    python import_shop_records.py records.xlsx             # save

The file needs a Sales sheet (Date, Sales, PhonePe, Profit, Notes) and/or
an Expenses sheet (Date, Type, Paid to, Amount, Notes) - the same layout
as the app's Shop Records export. Days already in the Sales Book and
expenses already entered are skipped, so running it twice adds nothing.
"""
import sys

from app import create_app
from app.utils.shop_records_io import read_workbook
from app.utils.shop_records_db import apply_import


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    dry_run = '--dry-run' in sys.argv
    if len(args) != 1:
        print(__doc__)
        sys.exit(1)

    with open(args[0], 'rb') as f:
        sales, expenses, errors = read_workbook(f.read())

    print(f"Read {len(sales)} sales days and {len(expenses)} expenses.")
    for err in errors:
        print(f"  left out: {err}")

    app = create_app()
    with app.app_context():
        result = apply_import(sales, expenses, dry_run=dry_run)

    print(("Would add" if dry_run else "Added") +
          f" {result['sales_added']} sales days "
          f"({result['sales_skipped']} already there) and "
          f"{result['expenses_added']} expenses "
          f"({result['expenses_skipped']} already there).")
    if dry_run:
        print("Dry run: nothing was saved.")


if __name__ == '__main__':
    main()
