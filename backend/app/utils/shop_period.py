"""Shop month helpers.

The shop's month runs from the 11th to the 10th of the next month
(e.g. 11 Feb - 10 Mar). These helpers are plain Python so they can be
tested without Flask or a database.
"""
from datetime import date

PERIOD_START_DAY = 11

MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']


def period_start(d):
    """First day (the 11th) of the shop month that contains date d."""
    if d.day >= PERIOD_START_DAY:
        return date(d.year, d.month, PERIOD_START_DAY)
    if d.month == 1:
        return date(d.year - 1, 12, PERIOD_START_DAY)
    return date(d.year, d.month - 1, PERIOD_START_DAY)


def period_end(start):
    """Last day (the 10th of next month) of the shop month starting at start."""
    if start.month == 12:
        return date(start.year + 1, 1, PERIOD_START_DAY - 1)
    return date(start.year, start.month + 1, PERIOD_START_DAY - 1)


def shift_period(start, months):
    """Start of the shop month `months` away (negative goes back)."""
    index = start.year * 12 + (start.month - 1) + months
    return date(index // 12, index % 12 + 1, PERIOD_START_DAY)


def period_label(start):
    """Readable label, e.g. '11 Feb - 10 Mar 2026'."""
    end = period_end(start)
    return (f"11 {MONTHS[start.month - 1]} - "
            f"10 {MONTHS[end.month - 1]} {end.year}")


def day_total(sales, phonepe, profit):
    """Total for a day, as the shop counts it: Sales + PhonePe + Profit."""
    return (sales or 0) + (phonepe or 0) + (profit or 0)


def sum_entries(entries):
    """Add up dicts with sales/phonepe/profit keys.

    Returns sales, phonepe, profit, total and days (number of entries).
    """
    totals = {'sales': 0, 'phonepe': 0, 'profit': 0}
    days = 0
    for e in entries:
        for key in totals:
            totals[key] += e.get(key) or 0
        days += 1
    totals['total'] = day_total(
        totals['sales'], totals['phonepe'], totals['profit'])
    totals['days'] = days
    return totals


def sum_amounts(entries):
    """Add up dicts with an 'amount' key (expenses).

    Returns amount (the month's Spent) and count (number of entries).
    """
    total = 0
    count = 0
    for e in entries:
        total += e.get('amount') or 0
        count += 1
    return {'amount': total, 'count': count}
