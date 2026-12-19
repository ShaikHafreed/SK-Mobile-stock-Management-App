from datetime import date
from decimal import Decimal, InvalidOperation
from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required
from app import db
from app.models.expense import Expense, EXPENSE_CATEGORIES
from app.utils.auth_helpers import (
    admin_required, staff_or_admin_required,
    log_activity, get_current_user
)
from app.utils.shop_period import (
    period_start, period_end, period_label, shift_period, sum_amounts
)

expenses_bp = Blueprint('expenses', __name__)


def _parse_date(value):
    try:
        return date.fromisoformat(str(value))
    except (TypeError, ValueError):
        return None


def _parse_amount(value):
    """Rupee amount > 0. Returns None if missing or invalid."""
    try:
        amount = Decimal(str(value).replace(',', '').strip())
    except (InvalidOperation, AttributeError):
        return None
    if not amount.is_finite() or amount <= 0:
        return None
    return amount


def _category_totals(rows):
    totals = {}
    for r in rows:
        totals[r['category']] = totals.get(r['category'], 0) + r['amount']
    return [
        {'category': key, 'label': EXPENSE_CATEGORIES.get(key, 'Other'),
         'amount': amount}
        for key, amount in sorted(totals.items(), key=lambda kv: -kv[1])
    ]


def _period_dict(start, entries):
    rows = [e.to_dict() for e in entries]
    return {
        'start': start.isoformat(),
        'end': period_end(start).isoformat(),
        'label': period_label(start),
        'spent': sum_amounts(rows),
        'by_category': _category_totals(rows),
        'entries': rows,
    }


# ─── CATEGORY LIST ────────────────────────────────────────────────────────────
@expenses_bp.route('/categories', methods=['GET'])
@jwt_required()
def get_categories():
    return jsonify({'categories': [
        {'key': k, 'label': v} for k, v in EXPENSE_CATEGORIES.items()
    ]}), 200


# ─── RECENT DESCRIPTIONS (for quick fill) ─────────────────────────────────────
@expenses_bp.route('/descriptions', methods=['GET'])
@jwt_required()
def get_descriptions():
    recent = Expense.query.order_by(
        Expense.expense_date.desc(), Expense.id.desc()).limit(200).all()
    seen = []
    for e in recent:
        pair = {'description': e.description, 'category': e.category}
        if pair['description'] not in [s['description'] for s in seen]:
            seen.append(pair)
        if len(seen) >= 12:
            break
    return jsonify({'descriptions': seen}), 200


# ─── ONE SHOP MONTH (11th to 10th) ────────────────────────────────────────────
@expenses_bp.route('/period', methods=['GET'])
@jwt_required()
def get_period():
    day = _parse_date(request.args.get('date')) if request.args.get(
        'date') else date.today()
    if day is None:
        return jsonify({'error': 'date must be YYYY-MM-DD'}), 400

    start = period_start(day)
    entries = Expense.query.filter(
        Expense.expense_date >= start,
        Expense.expense_date <= period_end(start)
    ).order_by(Expense.expense_date.asc(), Expense.id.asc()).all()

    data = _period_dict(start, entries)
    data['previous'] = shift_period(start, -1).isoformat()
    data['next'] = shift_period(start, 1).isoformat()
    return jsonify({'period': data}), 200


# ─── ALL SHOP MONTHS WITH SPENT ───────────────────────────────────────────────
@expenses_bp.route('/periods', methods=['GET'])
@jwt_required()
def get_periods():
    entries = Expense.query.order_by(
        Expense.expense_date.asc(), Expense.id.asc()).all()

    grouped = {}
    for e in entries:
        grouped.setdefault(period_start(e.expense_date), []).append(e)

    periods = []
    for start in sorted(grouped.keys(), reverse=True):
        p = _period_dict(start, grouped[start])
        p.pop('entries')
        periods.append(p)

    rows = [e.to_dict() for e in entries]
    return jsonify({
        'periods': periods,
        'months': len(periods),
        'grand_spent': sum_amounts(rows),
        'by_category': _category_totals(rows),
    }), 200


def _read_fields(data, partial=False):
    """Validate the body. Returns (fields, error)."""
    fields = {}

    if not partial or 'date' in data:
        d = _parse_date(data.get('date'))
        if d is None:
            return None, 'date is required (YYYY-MM-DD)'
        fields['expense_date'] = d

    if not partial or 'amount' in data:
        amount = _parse_amount(data.get('amount'))
        if amount is None:
            return None, 'amount must be a number above 0'
        fields['amount'] = amount

    if not partial or 'description' in data:
        description = (data.get('description') or '').strip()
        if not description:
            return None, 'description is required'
        fields['description'] = description[:200]

    if not partial or 'category' in data:
        category = data.get('category') or 'other'
        if category not in EXPENSE_CATEGORIES:
            return None, 'unknown category'
        fields['category'] = category

    if 'notes' in data:
        fields['notes'] = data.get('notes') or None

    return fields, None


# ─── ADD AN EXPENSE ───────────────────────────────────────────────────────────
@expenses_bp.route('/', methods=['POST'])
@staff_or_admin_required
def add_expense():
    current_user = get_current_user()
    fields, error = _read_fields(request.get_json() or {})
    if error:
        return jsonify({'error': error}), 400

    expense = Expense(
        created_by=current_user.id if current_user else None, **fields)
    db.session.add(expense)
    db.session.commit()

    log_activity(
        current_user.id,
        f"{current_user.username} added expense: {expense.description} "
        f"({expense.expense_date.strftime('%d-%m-%Y')})",
        module='expenses',
        record_id=expense.id
    )

    return jsonify({
        'message': 'Expense added',
        'expense': expense.to_dict()
    }), 201


# ─── EDIT AN EXPENSE ──────────────────────────────────────────────────────────
@expenses_bp.route('/<int:expense_id>', methods=['PUT'])
@staff_or_admin_required
def update_expense(expense_id):
    current_user = get_current_user()
    expense = Expense.query.get_or_404(expense_id)
    fields, error = _read_fields(request.get_json() or {}, partial=True)
    if error:
        return jsonify({'error': error}), 400

    for key, value in fields.items():
        setattr(expense, key, value)
    db.session.commit()

    log_activity(
        current_user.id,
        f"{current_user.username} edited expense: {expense.description} "
        f"({expense.expense_date.strftime('%d-%m-%Y')})",
        module='expenses',
        record_id=expense.id
    )

    return jsonify({
        'message': 'Expense updated',
        'expense': expense.to_dict()
    }), 200


# ─── DELETE AN EXPENSE (Admin only) ───────────────────────────────────────────
@expenses_bp.route('/<int:expense_id>', methods=['DELETE'])
@admin_required
def delete_expense(expense_id):
    current_user = get_current_user()
    expense = Expense.query.get_or_404(expense_id)
    label = (f"{expense.description} "
             f"({expense.expense_date.strftime('%d-%m-%Y')})")

    db.session.delete(expense)
    db.session.commit()

    log_activity(
        current_user.id,
        f"{current_user.username} deleted expense: {label}",
        module='expenses'
    )

    return jsonify({'message': 'Expense deleted'}), 200
