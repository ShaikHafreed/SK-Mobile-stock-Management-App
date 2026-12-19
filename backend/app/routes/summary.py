from flask import Blueprint, jsonify
from flask_jwt_extended import jwt_required
from app.models.daily_sale import DailySale
from app.models.expense import Expense
from app.utils.shop_period import build_summary

summary_bp = Blueprint('summary', __name__)


# ─── EVERY SHOP MONTH + FINAL AMOUNT ──────────────────────────────────────────
# Final amount = Sales + PhonePe + Profit - all expenses.
@summary_bp.route('/', methods=['GET'])
@jwt_required()
def get_summary():
    sales_rows = [
        {'date': s.sale_date, 'sales': float(s.sales or 0),
         'phonepe': float(s.phonepe or 0), 'profit': float(s.profit or 0)}
        for s in DailySale.query.all()
    ]
    expense_rows = [
        {'date': e.expense_date, 'amount': float(e.amount or 0)}
        for e in Expense.query.all()
    ]
    return jsonify(build_summary(sales_rows, expense_rows)), 200
