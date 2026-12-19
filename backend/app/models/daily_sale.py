from app import db
from datetime import datetime
from app.utils.shop_period import day_total


class DailySale(db.Model):
    """One day's takings in the shop's sales book."""
    __tablename__ = 'daily_sales'

    id = db.Column(db.Integer, primary_key=True)
    sale_date = db.Column(db.Date, nullable=False,
                          unique=True, index=True)
    sales = db.Column(db.Numeric(12, 2), default=0, nullable=False)
    phonepe = db.Column(db.Numeric(12, 2), default=0, nullable=False)
    profit = db.Column(db.Numeric(12, 2), default=0, nullable=False)
    notes = db.Column(db.Text, nullable=True)
    created_by = db.Column(db.Integer, db.ForeignKey('users.id'),
                           nullable=True)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow,
                           onupdate=datetime.utcnow)

    def to_dict(self):
        sales = float(self.sales or 0)
        phonepe = float(self.phonepe or 0)
        profit = float(self.profit or 0)
        return {
            'id': self.id,
            'date': self.sale_date.isoformat(),
            'sales': sales,
            'phonepe': phonepe,
            'profit': profit,
            'total': day_total(sales, phonepe, profit),
            'notes': self.notes,
        }
