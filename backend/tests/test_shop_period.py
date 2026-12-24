"""Tests for the 11th-to-10th shop month helpers.

Run from backend/:  python -m unittest discover tests
(no database or Flask needed)
"""
import importlib.util
import os
import unittest
from datetime import date

_PATH = os.path.join(os.path.dirname(__file__), '..', 'app', 'utils',
                     'shop_period.py')
_spec = importlib.util.spec_from_file_location('shop_period', _PATH)
sp = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(sp)


class ShopPeriodTests(unittest.TestCase):
    def test_start_on_or_after_11th(self):
        self.assertEqual(sp.period_start(date(2026, 2, 11)),
                         date(2026, 2, 11))
        self.assertEqual(sp.period_start(date(2026, 2, 28)),
                         date(2026, 2, 11))

    def test_start_before_11th_goes_to_previous_month(self):
        self.assertEqual(sp.period_start(date(2026, 3, 10)),
                         date(2026, 2, 11))
        self.assertEqual(sp.period_start(date(2026, 1, 5)),
                         date(2025, 12, 11))

    def test_end_and_year_rollover(self):
        self.assertEqual(sp.period_end(date(2026, 2, 11)),
                         date(2026, 3, 10))
        self.assertEqual(sp.period_end(date(2026, 12, 11)),
                         date(2027, 1, 10))

    def test_shift(self):
        self.assertEqual(sp.shift_period(date(2026, 12, 11), 1),
                         date(2027, 1, 11))
        self.assertEqual(sp.shift_period(date(2026, 1, 11), -1),
                         date(2025, 12, 11))

    def test_label(self):
        self.assertEqual(sp.period_label(date(2026, 2, 11)),
                         '11 Feb - 10 Mar 2026')
        self.assertEqual(sp.period_label(date(2026, 12, 11)),
                         '11 Dec - 10 Jan 2027')

    def test_totals(self):
        rows = [
            {'sales': 1000, 'phonepe': 100, 'profit': 300},
            {'sales': 500, 'phonepe': 0, 'profit': 150},
        ]
        t = sp.sum_entries(rows)
        self.assertEqual(t['sales'], 1500)
        self.assertEqual(t['phonepe'], 100)
        self.assertEqual(t['profit'], 450)
        self.assertEqual(t['total'], 2050)
        self.assertEqual(t['days'], 2)

    def test_spent(self):
        rows = [{'amount': 10000}, {'amount': 630}, {'amount': 20000}]
        s = sp.sum_amounts(rows)
        self.assertEqual(s['amount'], 30630)
        self.assertEqual(s['count'], 3)
        self.assertEqual(sp.sum_amounts([])['amount'], 0)

    def test_summary(self):
        sales = [
            {'date': date(2026, 3, 9), 'sales': 1000, 'phonepe': 100,
             'profit': 300},
            {'date': date(2026, 3, 12), 'sales': 500, 'phonepe': 0,
             'profit': 150},
        ]
        expenses = [
            {'date': date(2026, 3, 10), 'amount': 400},
            {'date': date(2026, 4, 15), 'amount': 2000},
        ]
        result = sp.build_summary(sales, expenses)
        labels = [m['label'] for m in result['months']]
        self.assertEqual(labels, ['11 Apr - 10 May 2026',
                                  '11 Mar - 10 Apr 2026',
                                  '11 Feb - 10 Mar 2026'])
        feb = result['months'][2]
        self.assertEqual(feb['total'], 1400)
        self.assertEqual(feb['spent'], 400)
        self.assertEqual(feb['net'], 1000)
        apr = result['months'][0]
        self.assertEqual(apr['total'], 0)
        self.assertEqual(apr['net'], -2000)
        o = result['overall']
        self.assertEqual(o['months'], 3)
        self.assertEqual(o['sales_months'], 2)
        self.assertEqual(o['total'], 2050)
        self.assertEqual(o['spent'], 2400)
        self.assertEqual(o['final_amount'], -350)

    def test_empty_totals(self):
        t = sp.sum_entries([])
        self.assertEqual(t['total'], 0)
        self.assertEqual(t['days'], 0)


if __name__ == '__main__':
    unittest.main()
