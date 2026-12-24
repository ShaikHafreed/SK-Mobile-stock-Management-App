"""Tests for the shop records Excel export/import.

Run from backend/:  python -m unittest discover tests
(needs openpyxl from requirements.txt; no database or Flask)
"""
import importlib.util
import os
import sys
import unittest
from datetime import date
from decimal import Decimal

_HERE = os.path.dirname(__file__)


def _load(name):
    path = os.path.join(_HERE, '..', 'app', 'utils', f'{name}.py')
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


io_mod = _load('shop_records_io')
sp = _load('shop_period')


class ParseTests(unittest.TestCase):
    def test_dates(self):
        self.assertEqual(io_mod.parse_date('2026-02-11'), date(2026, 2, 11))
        self.assertEqual(io_mod.parse_date('11/02/2026'), date(2026, 2, 11))
        self.assertEqual(io_mod.parse_date('11/02/26'), date(2026, 2, 11))
        self.assertIsNone(io_mod.parse_date('tomorrow'))

    def test_amounts(self):
        self.assertEqual(io_mod.parse_amount('Rs 1,00,565'),
                         Decimal('100565'))
        self.assertEqual(io_mod.parse_amount(''), Decimal('0'))
        self.assertEqual(io_mod.parse_amount('-'), Decimal('0'))
        self.assertIsNone(io_mod.parse_amount('abc'))
        self.assertIsNone(io_mod.parse_amount('', allow_blank=False))

    def test_types(self):
        self.assertEqual(io_mod.parse_type('Shop rent'), 'rent')
        self.assertEqual(io_mod.parse_type('current_bill'), 'current_bill')
        self.assertEqual(io_mod.parse_type('ACT BILL'), 'act_bill')
        self.assertEqual(io_mod.parse_type(''), 'other')
        self.assertIsNone(io_mod.parse_type('lottery'))

    def test_sales_rows(self):
        rows = [
            ['Date', 'Sales', 'PhonePe', 'Profit', 'Notes'],
            ['11/02/2026', 1000, 100, 300, None],
            [None, None, None, None, None],
            ['11/02/2026', 5, 5, 5, None],
            ['bad', 1, 1, 1, None],
            ['12/02/2026', 'x', 1, 1, None],
            ['13/02/2026', '', '', '', 'shop closed'],
        ]
        entries, errors = io_mod.parse_sales_rows(rows)
        self.assertEqual([e['date'] for e in entries],
                         [date(2026, 2, 11), date(2026, 2, 13)])
        self.assertEqual(entries[1]['notes'], 'shop closed')
        self.assertEqual(len(errors), 3)

    def test_missing_columns(self):
        entries, errors = io_mod.parse_sales_rows([['Date', 'Sales']])
        self.assertEqual(entries, [])
        self.assertIn('PhonePe', errors[0])

    def test_expense_rows(self):
        rows = [
            ['Date', 'Type', 'Paid to', 'Amount', 'Notes'],
            ['11/04/2026', 'Shop rent', 'Shop rent', 10000, None],
            ['15/04/2026', 'Stock purchase', 'Supplier A', '23,450', None],
            ['16/04/2026', 'Stock purchase', '', 10, None],
            ['17/04/2026', 'Other', 'Stand', 0, None],
            ['18/04/2026', 'Lottery', 'X', 5, None],
        ]
        entries, errors = io_mod.parse_expense_rows(rows)
        self.assertEqual(len(entries), 2)
        self.assertEqual(entries[1]['category'], 'stock')
        self.assertEqual(entries[1]['amount'], Decimal('23450'))
        self.assertEqual(len(errors), 3)


class RoundTripTests(unittest.TestCase):
    def test_export_then_import(self):
        sales = [
            {'date': date(2026, 2, 11), 'sales': 1000, 'phonepe': 100,
             'profit': 300, 'notes': None},
            {'date': date(2026, 3, 12), 'sales': 500, 'phonepe': 0,
             'profit': 150, 'notes': 'two days'},
        ]
        expenses = [
            {'date': date(2026, 3, 10), 'category': 'rent',
             'description': 'Shop rent', 'amount': 400, 'notes': None},
        ]
        summary = sp.build_summary(sales, expenses)
        buffer = io_mod.build_workbook(sales, expenses, summary)

        got_sales, got_expenses, errors = io_mod.read_workbook(
            buffer.getvalue())
        self.assertEqual(errors, [])
        self.assertEqual([s['date'] for s in got_sales],
                         [date(2026, 2, 11), date(2026, 3, 12)])
        self.assertEqual(got_sales[1]['notes'], 'two days')
        self.assertEqual(got_expenses[0]['category'], 'rent')
        self.assertEqual(got_expenses[0]['amount'], Decimal('400'))


if __name__ == '__main__':
    unittest.main()
