"""Excel export and import for the shop records (Sales Book + Expenses).

Plain functions with no Flask or database, so they can be tested alone.
The export and the import use the same sheets and columns, so an exported
file can be edited in Excel and imported again:

  Sales sheet:    Date | Sales | PhonePe | Profit | Notes
  Expenses sheet: Date | Type | Paid to | Amount | Notes
"""
import io
from datetime import date, datetime
from decimal import Decimal, InvalidOperation

from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font, PatternFill

SALES_HEADERS = ['Date', 'Sales', 'PhonePe', 'Profit', 'Notes']
EXPENSE_HEADERS = ['Date', 'Type', 'Paid to', 'Amount', 'Notes']

# Same keys as EXPENSE_CATEGORIES in app/models/expense.py (kept here too so
# this module needs no database imports).
EXPENSE_TYPES = {
    'rent': 'Shop rent',
    'current_bill': 'Current bill',
    'act_bill': 'ACT bill',
    'stock': 'Stock purchase',
    'accessories': 'Accessories',
    'other': 'Other',
}


# ─── READING CELLS ────────────────────────────────────────────────────────────
def parse_date(value):
    """Date from a cell: a date, or text like 2026-02-11, 11/02/2026,
    11-02-2026 or 11/02/26. Returns None if it can't be read."""
    if isinstance(value, datetime):
        return value.date()
    if isinstance(value, date):
        return value
    text = str(value or '').strip()
    if not text:
        return None
    for fmt in ('%Y-%m-%d', '%d/%m/%Y', '%d-%m-%Y', '%d/%m/%y',
                '%d-%m-%y', '%d.%m.%Y'):
        try:
            return datetime.strptime(text, fmt).date()
        except ValueError:
            continue
    return None


def parse_amount(value, allow_blank=True):
    """Rupee amount >= 0 from a cell. Blank is 0 when allow_blank.
    Returns None if it can't be read."""
    if value is None or str(value).strip() in ('', '-'):
        return Decimal('0') if allow_blank else None
    text = str(value).replace(',', '').replace('Rs', '').replace('₹', '')
    try:
        amount = Decimal(text.strip())
    except InvalidOperation:
        return None
    if not amount.is_finite() or amount < 0:
        return None
    return amount


def parse_type(value):
    """Expense type key from a key or a label (any case). Blank is other.
    Returns None if unknown."""
    text = str(value or '').strip().lower()
    if not text:
        return 'other'
    for key, label in EXPENSE_TYPES.items():
        if text in (key, label.lower(), key.replace('_', ' ')):
            return key
    return None


def _header_index(header_row, names):
    """Map wanted column names to their position, ignoring case/spaces."""
    found = {}
    cleaned = [str(h or '').strip().lower() for h in header_row]
    for name in names:
        if name.lower() in cleaned:
            found[name] = cleaned.index(name.lower())
    return found


def _is_blank(row):
    return all(c is None or str(c).strip() == '' for c in row)


# ─── PARSING SHEETS ───────────────────────────────────────────────────────────
def parse_sales_rows(rows):
    """rows: list of rows, the first being the header.

    Returns (entries, errors). Each entry has date, sales, phonepe, profit,
    notes. Each error says which row and why it was left out.
    """
    if not rows:
        return [], []
    idx = _header_index(rows[0], SALES_HEADERS)
    missing = [h for h in SALES_HEADERS[:4] if h not in idx]
    if missing:
        return [], [f"Sales sheet is missing column(s): {', '.join(missing)}"]

    entries, errors, seen = [], [], set()
    for n, row in enumerate(rows[1:], start=2):
        row = list(row) + [None] * (len(SALES_HEADERS) - len(row))
        if _is_blank(row):
            continue
        d = parse_date(row[idx['Date']])
        if d is None:
            errors.append(f"Sales row {n}: date not readable")
            continue
        if d in seen:
            errors.append(f"Sales row {n}: {d.isoformat()} appears twice")
            continue
        values = {}
        for key, col in (('sales', 'Sales'), ('phonepe', 'PhonePe'),
                         ('profit', 'Profit')):
            values[key] = parse_amount(row[idx[col]])
            if values[key] is None:
                errors.append(f"Sales row {n}: {col} is not a number")
                break
        else:
            notes = row[idx['Notes']] if 'Notes' in idx else None
            seen.add(d)
            entries.append({'date': d, 'notes': (str(notes).strip()
                                                  if notes else None),
                            **values})
    return entries, errors


def parse_expense_rows(rows):
    """rows: list of rows, the first being the header.

    Returns (entries, errors). Each entry has date, category, description,
    amount, notes.
    """
    if not rows:
        return [], []
    idx = _header_index(rows[0], EXPENSE_HEADERS)
    missing = [h for h in ('Date', 'Paid to', 'Amount') if h not in idx]
    if missing:
        return [], [
            f"Expenses sheet is missing column(s): {', '.join(missing)}"]

    entries, errors = [], []
    for n, row in enumerate(rows[1:], start=2):
        row = list(row) + [None] * (len(EXPENSE_HEADERS) - len(row))
        if _is_blank(row):
            continue
        d = parse_date(row[idx['Date']])
        if d is None:
            errors.append(f"Expenses row {n}: date not readable")
            continue
        description = str(row[idx['Paid to']] or '').strip()
        if not description:
            errors.append(f"Expenses row {n}: Paid to is empty")
            continue
        amount = parse_amount(row[idx['Amount']], allow_blank=False)
        if amount is None or amount <= 0:
            errors.append(f"Expenses row {n}: Amount must be above 0")
            continue
        category = parse_type(row[idx['Type']]) if 'Type' in idx else 'other'
        if category is None:
            errors.append(f"Expenses row {n}: Type not known")
            continue
        notes = row[idx['Notes']] if 'Notes' in idx else None
        entries.append({
            'date': d, 'category': category,
            'description': description[:200], 'amount': amount,
            'notes': str(notes).strip() if notes else None,
        })
    return entries, errors


def read_workbook(file_bytes):
    """Read the Sales and Expenses sheets from .xlsx bytes.

    Returns (sales, expenses, errors). A missing sheet is fine: it just
    adds nothing.
    """
    wb = load_workbook(io.BytesIO(file_bytes), data_only=True,
                       read_only=True)
    names = {name.strip().lower(): name for name in wb.sheetnames}
    sales, expenses, errors = [], [], []
    if 'sales' in names:
        rows = [list(r) for r in wb[names['sales']].iter_rows(values_only=True)]
        sales, e = parse_sales_rows(rows)
        errors += e
    if 'expenses' in names:
        rows = [list(r) for r in
                wb[names['expenses']].iter_rows(values_only=True)]
        expenses, e = parse_expense_rows(rows)
        errors += e
    if 'sales' not in names and 'expenses' not in names:
        errors.append('No sheet named Sales or Expenses was found')
    return sales, expenses, errors


# ─── WRITING THE EXPORT ───────────────────────────────────────────────────────
_HEADER_FILL = PatternFill(start_color='1565C0', end_color='1565C0',
                           fill_type='solid')
_TOTAL_FILL = PatternFill(start_color='E3F2FD', end_color='E3F2FD',
                          fill_type='solid')
_MONEY = '#,##0'


def _header(ws, headers, widths):
    ws.append(headers)
    for col, width in enumerate(widths, start=1):
        cell = ws.cell(row=1, column=col)
        cell.fill = _HEADER_FILL
        cell.font = Font(color='FFFFFF', bold=True)
        cell.alignment = Alignment(horizontal='center')
        ws.column_dimensions[cell.column_letter].width = width
    ws.freeze_panes = 'A2'


def _bold_row(ws, row):
    for cell in ws[row]:
        cell.font = Font(bold=True)
        cell.fill = _TOTAL_FILL


def build_workbook(sales, expenses, summary):
    """Excel file (BytesIO) with Summary, Sales and Expenses sheets.

    sales: dicts with date, sales, phonepe, profit, notes.
    expenses: dicts with date, category, description, amount, notes.
    summary: the result of shop_period.build_summary.
    """
    wb = Workbook()

    # Summary
    ws = wb.active
    ws.title = 'Summary'
    _header(ws, ['Month (11th to 10th)', 'Sales', 'PhonePe', 'Profit',
                 'Total (S+P+P)', 'Spent', 'Left'],
            [26, 14, 14, 14, 16, 14, 14])
    for m in reversed(summary['months']):
        ws.append([m['label'], m['sales'], m['phonepe'], m['profit'],
                   m['total'], m['spent'], m['net']])
    o = summary['overall']
    ws.append(['All months', o['sales'], o['phonepe'], o['profit'],
               o['total'], o['spent'], o['final_amount']])
    _bold_row(ws, ws.max_row)
    ws.append([])
    ws.append(['Final amount (Sales + PhonePe + Profit - all expenses)',
               o['final_amount']])
    _bold_row(ws, ws.max_row)
    for row in ws.iter_rows(min_row=2, min_col=2):
        for cell in row:
            cell.number_format = _MONEY

    # Sales
    ws = wb.create_sheet('Sales')
    _header(ws, SALES_HEADERS, [14, 14, 14, 14, 30])
    for s in sorted(sales, key=lambda r: r['date']):
        ws.append([s['date'], s['sales'], s['phonepe'], s['profit'],
                   s.get('notes') or ''])
        ws.cell(row=ws.max_row, column=1).number_format = 'DD/MM/YYYY'
        for col in (2, 3, 4):
            ws.cell(row=ws.max_row, column=col).number_format = _MONEY

    # Expenses
    ws = wb.create_sheet('Expenses')
    _header(ws, EXPENSE_HEADERS, [14, 18, 30, 14, 30])
    for e in sorted(expenses, key=lambda r: r['date']):
        ws.append([e['date'], EXPENSE_TYPES.get(e['category'], 'Other'),
                   e['description'], e['amount'], e.get('notes') or ''])
        ws.cell(row=ws.max_row, column=1).number_format = 'DD/MM/YYYY'
        ws.cell(row=ws.max_row, column=4).number_format = _MONEY

    buffer = io.BytesIO()
    wb.save(buffer)
    buffer.seek(0)
    return buffer
