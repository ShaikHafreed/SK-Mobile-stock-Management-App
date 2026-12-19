from datetime import date
from decimal import Decimal, InvalidOperation
from flask import Blueprint, request, jsonify
from flask_jwt_extended import jwt_required
from sqlalchemy.exc import IntegrityError
from app import db
from app.models.daily_sale import DailySale
from app.utils.auth_helpers import (
    admin_required, staff_or_admin_required,
    log_activity, get_current_user
)
from app.utils.shop_period import (
    period_start, period_end, period_label, shift_period, sum_entries
)

sales_bp = Blueprint('sales', __name__)

AMOUNT_FIELDS = ('sales', 'phonepe', 'profit')


def _parse_date(value):
    try:
        return date.fromisoformat(str(value))
    except (TypeError, ValueError):
        return None


def _parse_amount(value):
    """Rupee amount >= 0. Blank means 0. Returns None if invalid."""
    if value is None or value == '':
        return Decimal('0')
    try:
        amount = Decimal(str(value).replace(',', '').strip())
    except InvalidOperation:
        return None
    if amount < 0 or not amount.is_finite():
        return None
    return amount


def _period_dict(start, entries):
    rows = [e.to_dict() for e in entries]
    return {
        'start': start.isoformat(),
        'end': period_end(start).isoformat(),
        'label': period_label(start),
        'totals': sum_entries(rows),
        'entries': rows,
    }


# ─── ONE SHOP MONTH (11th to 10th) ────────────────────────────────────────────
# ?date=YYYY-MM-DD picks the month that contains that day (default: today).
@sales_bp.route('/period', methods=['GET'])
@jwt_required()
def get_period():
    day = _parse_date(request.args.get('date')) if request.args.get(
        'date') else date.today()
    if day is None:
        return jsonify({'error': 'date must be YYYY-MM-DD'}), 400

    start = period_start(day)
    entries = DailySale.query.filter(
        DailySale.sale_date >= start,
        DailySale.sale_date <= period_end(start)
    ).order_by(DailySale.sale_date.asc()).all()

    data = _period_dict(start, entries)
    data['previous'] = shift_period(start, -1).isoformat()
    data['next'] = shift_period(start, 1).isoformat()
    return jsonify({'period': data}), 200


# ─── ALL SHOP MONTHS WITH TOTALS ──────────────────────────────────────────────
@sales_bp.route('/periods', methods=['GET'])
@jwt_required()
def get_periods():
    entries = DailySale.query.order_by(DailySale.sale_date.asc()).all()

    grouped = {}
    for e in entries:
        grouped.setdefault(period_start(e.sale_date), []).append(e)

    periods = []
    for start in sorted(grouped.keys(), reverse=True):
        p = _period_dict(start, grouped[start])
        p.pop('entries')
        periods.append(p)

    return jsonify({
        'periods': periods,
        'months': len(periods),
        'grand_totals': sum_entries([e.to_dict() for e in entries]),
    }), 200


# ─── ADD A DAY ────────────────────────────────────────────────────────────────
@sales_bp.route('/', methods=['POST'])
@staff_or_admin_required
def add_day():
    current_user = get_current_user()
    data = request.get_json() or {}

    sale_date = _parse_date(data.get('date'))
    if sale_date is None:
        return jsonify({'error': 'date is required (YYYY-MM-DD)'}), 400

    amounts = {}
    for field in AMOUNT_FIELDS:
        amounts[field] = _parse_amount(data.get(field))
        if amounts[field] is None:
            return jsonify({
                'error': f'{field} must be a number, 0 or more'
            }), 400

    if DailySale.query.filter_by(sale_date=sale_date).first():
        return jsonify({
            'error': f'{sale_date.strftime("%d-%m-%Y")} is already '
                     'entered. Edit that day instead.'
        }), 409

    entry = DailySale(
        sale_date=sale_date,
        notes=data.get('notes') or None,
        created_by=current_user.id if current_user else None,
        **amounts
    )
    db.session.add(entry)
    try:
        db.session.commit()
    except IntegrityError:
        db.session.rollback()
        return jsonify({
            'error': 'That day is already entered. Edit it instead.'
        }), 409

    log_activity(
        current_user.id,
        f"{current_user.username} added sales for "
        f"{sale_date.strftime('%d-%m-%Y')}",
        module='sales',
        record_id=entry.id
    )

    return jsonify({
        'message': 'Day added',
        'entry': entry.to_dict()
    }), 201


# ─── EDIT A DAY ───────────────────────────────────────────────────────────────
@sales_bp.route('/<int:entry_id>', methods=['PUT'])
@staff_or_admin_required
def update_day(entry_id):
    current_user = get_current_user()
    entry = DailySale.query.get_or_404(entry_id)
    data = request.get_json() or {}

    if 'date' in data:
        new_date = _parse_date(data.get('date'))
        if new_date is None:
            return jsonify({'error': 'date must be YYYY-MM-DD'}), 400
        clash = DailySale.query.filter(
            DailySale.sale_date == new_date,
            DailySale.id != entry.id
        ).first()
        if clash:
            return jsonify({
                'error': f'{new_date.strftime("%d-%m-%Y")} is already '
                         'entered.'
            }), 409
        entry.sale_date = new_date

    for field in AMOUNT_FIELDS:
        if field in data:
            amount = _parse_amount(data.get(field))
            if amount is None:
                return jsonify({
                    'error': f'{field} must be a number, 0 or more'
                }), 400
            setattr(entry, field, amount)

    if 'notes' in data:
        entry.notes = data.get('notes') or None

    db.session.commit()

    log_activity(
        current_user.id,
        f"{current_user.username} edited sales for "
        f"{entry.sale_date.strftime('%d-%m-%Y')}",
        module='sales',
        record_id=entry.id
    )

    return jsonify({
        'message': 'Day updated',
        'entry': entry.to_dict()
    }), 200


# ─── DELETE A DAY (Admin only) ────────────────────────────────────────────────
@sales_bp.route('/<int:entry_id>', methods=['DELETE'])
@admin_required
def delete_day(entry_id):
    current_user = get_current_user()
    entry = DailySale.query.get_or_404(entry_id)
    label = entry.sale_date.strftime('%d-%m-%Y')

    db.session.delete(entry)
    db.session.commit()

    log_activity(
        current_user.id,
        f"{current_user.username} deleted sales for {label}",
        module='sales'
    )

    return jsonify({'message': 'Day deleted'}), 200
