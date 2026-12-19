from app import db
from datetime import datetime

# Kinds of shop spending. Keys are stored; labels are shown in the app.
EXPENSE_CATEGORIES = {
    'rent': 'Shop rent',
    'current_bill': 'Current bill',
    'act_bill': 'ACT bill',
    'stock': 'Stock purchase',
    'accessories': 'Accessories',
    'other': 'Other',
}


class Expense(db.Model):
    """Money spent by the shop: rent, bills, stock buys from suppliers."""
    __tablename__ = 'shop_expenses'

    id = db.Column(db.Integer, primary_key=True)
    expense_date = db.Column(db.Date, nullable=False, index=True)
    category = db.Column(db.String(30), nullable=False, default='other')
    description = db.Column(db.String(200), nullable=False)
    amount = db.Column(db.Numeric(12, 2), nullable=False, default=0)
    notes = db.Column(db.Text, nullable=True)
    created_by = db.Column(db.Integer, db.ForeignKey('users.id'),
                           nullable=True)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow,
                           onupdate=datetime.utcnow)

    def to_dict(self):
        return {
            'id': self.id,
            'date': self.expense_date.isoformat(),
            'category': self.category,
            'category_label': EXPENSE_CATEGORIES.get(
                self.category, 'Other'),
            'description': self.description,
            'amount': float(self.amount or 0),
            'notes': self.notes,
        }
