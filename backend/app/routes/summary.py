from flask import Blueprint, jsonify, request, send_file
from flask_jwt_extended import jwt_required
from app.models.daily_sale import DailySale
from app.models.expense import Expense
from app.utils.auth_helpers import (
    admin_required, staff_or_admin_required, log_activity, get_current_user
)
from app.utils.shop_period import build_summary
from app.utils.shop_records_io import build_workbook, read_workbook
from app.utils.shop_records_db import apply_import

summary_bp = Blueprint('summary', __name__)

XLSX_MIME = ('application/vnd.openxmlformats-officedocument.'
             'spreadsheetml.sheet')


def _sales_rows():
    return [
        {'date': s.sale_date, 'sales': float(s.sales or 0),
         'phonepe': float(s.phonepe or 0), 'profit': float(s.profit or 0),
         'notes': s.notes}
        for s in DailySale.query.order_by(DailySale.sale_date).all()
    ]


def _expense_rows():
    return [
        {'date': e.expense_date, 'category': e.category,
         'description': e.description, 'amount': float(e.amount or 0),
         'notes': e.notes}
        for e in Expense.query.order_by(Expense.expense_date,
                                        Expense.id).all()
    ]


# ─── EVERY SHOP MONTH + FINAL AMOUNT ──────────────────────────────────────────
# Final amount = Sales + PhonePe + Profit - all expenses.
@summary_bp.route('/', methods=['GET'])
@jwt_required()
def get_summary():
    return jsonify(build_summary(_sales_rows(), _expense_rows())), 200


# ─── EXPORT EVERYTHING TO EXCEL ───────────────────────────────────────────────
# Sheets: Summary, Sales, Expenses. Sales and Expenses use the same columns
# as the import, so the file can be edited and imported again.
@summary_bp.route('/export', methods=['GET'])
@staff_or_admin_required
def export_records():
    current_user = get_current_user()
    sales, expenses = _sales_rows(), _expense_rows()
    buffer = build_workbook(sales, expenses, build_summary(sales, expenses))

    log_activity(
        current_user.id,
        f"{current_user.username} exported shop records Excel",
        module='excel'
    )

    return send_file(buffer, as_attachment=True,
                     download_name='SR_Mobiles_Shop_Records.xlsx',
                     mimetype=XLSX_MIME)


# ─── IMPORT FROM EXCEL (Admin only) ───────────────────────────────────────────
# Form field "file": an .xlsx with a Sales and/or Expenses sheet. Add
# ?dry_run=true to check the file without saving. Nothing already entered
# is overwritten.
@summary_bp.route('/import', methods=['POST'])
@admin_required
def import_records():
    current_user = get_current_user()
    file = request.files.get('file')
    if not file or not file.filename.lower().endswith('.xlsx'):
        return jsonify({'error': 'Upload an .xlsx file as "file"'}), 400

    try:
        sales, expenses, errors = read_workbook(file.read())
    except Exception:
        return jsonify({'error': 'Could not read that Excel file'}), 400

    dry_run = request.args.get('dry_run') == 'true'
    result = apply_import(sales, expenses,
                          user_id=current_user.id, dry_run=dry_run)

    if not dry_run:
        log_activity(
            current_user.id,
            f"{current_user.username} imported shop records: "
            f"{result['sales_added']} days, "
            f"{result['expenses_added']} expenses",
            module='summary'
        )

    return jsonify({'dry_run': dry_run, 'left_out': errors,
                    **result}), 200
