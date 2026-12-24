"""Load imported shop records into the database (used by the import route
and by import_shop_records.py)."""
from app import db
from app.models.daily_sale import DailySale
from app.models.expense import Expense


def apply_import(sales, expenses, user_id=None, dry_run=False):
    """Add parsed rows. Never overwrites anything already entered:

    - a sales day whose date is already in the Sales Book is skipped;
    - an expense with the same date, Paid to and amount as one already
      there is skipped.

    Returns counts of added and skipped rows. With dry_run, nothing is
    saved.
    """
    existing_days = {d for (d,) in db.session.query(DailySale.sale_date)}
    existing_expenses = {
        (e.expense_date, e.description.strip().lower(), float(e.amount))
        for e in Expense.query.all()
    }

    result = {'sales_added': 0, 'sales_skipped': 0,
              'expenses_added': 0, 'expenses_skipped': 0}

    for s in sales:
        if s['date'] in existing_days:
            result['sales_skipped'] += 1
            continue
        existing_days.add(s['date'])
        db.session.add(DailySale(
            sale_date=s['date'], sales=s['sales'], phonepe=s['phonepe'],
            profit=s['profit'], notes=s.get('notes'), created_by=user_id))
        result['sales_added'] += 1

    for e in expenses:
        key = (e['date'], e['description'].strip().lower(),
               float(e['amount']))
        if key in existing_expenses:
            result['expenses_skipped'] += 1
            continue
        existing_expenses.add(key)
        db.session.add(Expense(
            expense_date=e['date'], category=e['category'],
            description=e['description'], amount=e['amount'],
            notes=e.get('notes'), created_by=user_id))
        result['expenses_added'] += 1

    if dry_run:
        db.session.rollback()
    else:
        db.session.commit()
    return result
