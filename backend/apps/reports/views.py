from decimal import Decimal
from datetime import datetime, time, timedelta
from django.db.models import Sum, Count, F, ExpressionWrapper, DecimalField
from django.utils import timezone
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import permissions
from apps.sales.models import Sale, SaleItem, Payment, SaleStatus
from apps.inventory.models import Inventory
from apps.locations.models import Location
from apps.products.models import Product
from apps.core.permissions import IsManagerOrAdmin
from apps.expenses.models import Expense
from apps.customers.models import Customer


class BusinessOverviewView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        today = timezone.localdate()
        period = request.query_params.get('period', 'week')
        if period == 'today':
            start_date, end_date = today, today + timedelta(days=1)
        elif period == 'yesterday':
            start_date, end_date = today - timedelta(days=1), today
        elif period == 'month':
            start_date = today.replace(day=1)
            end_date = (start_date.replace(day=28) + timedelta(days=4)).replace(day=1)
        else:
            start_date = today - timedelta(days=today.weekday())
            end_date = start_date + timedelta(days=7)
        start = timezone.make_aware(datetime.combine(start_date, time.min))
        end = timezone.make_aware(datetime.combine(end_date, time.min))
        department = request.query_params.get('department', 'All').upper()
        if department not in {'ALL', 'GROCERY', 'BUTCHERY'}:
            department = 'ALL'

        sales = Sale.objects.filter(
            status=SaleStatus.COMPLETED, created_at__gte=start, created_at__lt=end,
        )
        inventory = Inventory.objects.filter(product__is_active=True)
        expenses = Expense.objects.filter(date__gte=start_date, date__lt=end_date)
        if department != 'ALL':
            sales = sales.filter(location__department=department)
            inventory = inventory.filter(location__department=department)
            expenses = expenses.filter(location__department=department)

        net_sales = sales.aggregate(total=Sum('total_amount'))['total'] or Decimal('0')
        expense_total = expenses.aggregate(total=Sum('amount'))['total'] or Decimal('0')
        stock_alerts = inventory.filter(
            quantity_on_hand__lte=F('reorder_level')
        ).values('product_id').distinct().count()

        product_totals = {}
        cost_of_goods = Decimal('0')
        items = SaleItem.objects.filter(sale__in=sales).select_related('sale', 'product', 'product__unit')
        for item in items:
            factor = (
                (item.sale.subtotal_amount - item.sale.discount_amount) / item.sale.subtotal_amount
                if item.sale.subtotal_amount else Decimal('1')
            )
            revenue = item.unit_sale_price * item.quantity * factor
            cost = item.unit_cost_price * item.quantity
            cost_of_goods += cost
            row = product_totals.setdefault(str(item.product_id), {
                'name': item.product.name,
                'unit': item.product.unit.short_code,
                'quantity': Decimal('0'),
                'revenue': Decimal('0'),
            })
            row['quantity'] += item.quantity
            row['revenue'] += revenue

        net_sales_before_tax = sales.aggregate(
            subtotal=Sum('subtotal_amount'), discount=Sum('discount_amount')
        )
        profit_revenue = (
            (net_sales_before_tax['subtotal'] or Decimal('0')) -
            (net_sales_before_tax['discount'] or Decimal('0'))
        )
        gross_profit = profit_revenue - cost_of_goods
        gross_margin = gross_profit / profit_revenue * 100 if profit_revenue else Decimal('0')
        top_sellers = sorted(
            product_totals.values(), key=lambda row: (row['quantity'], row['revenue']), reverse=True
        )[:5]

        return Response({
            'period': period,
            'department': department,
            'start_date': str(start_date),
            'end_date': str(end_date),
            'net_sales': str(net_sales),
            'transactions': sales.count(),
            'gross_profit': str(gross_profit),
            'gross_margin': str(gross_margin),
            'stock_alerts': stock_alerts,
            'operating_expenses': str(expense_total),
            'customer_credit': str(
                Customer.objects.filter(is_active=True).aggregate(total=Sum('current_balance'))['total'] or Decimal('0')
            ),
            'top_sellers': [{
                'name': row['name'], 'unit': row['unit'],
                'quantity': str(row['quantity']), 'revenue': str(row['revenue']),
            } for row in top_sellers],
        })

class DailySalesSummaryView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        today = timezone.localdate()
        date_str = request.query_params.get('date', str(today))

        sales_qs = Sale.objects.filter(
            created_at__date=date_str, status=SaleStatus.COMPLETED
        )

        total_revenue = sales_qs.aggregate(total=Sum('total_amount'))['total'] or Decimal('0.0000')
        transactions_count = sales_qs.count()

        # By Location
        outlet_breakdown = []
        for loc in Location.objects.filter(is_active=True):
            loc_sales = sales_qs.filter(location=loc)
            loc_rev = loc_sales.aggregate(total=Sum('total_amount'))['total'] or Decimal('0.0000')
            outlet_breakdown.append({
                'location_id': str(loc.id),
                'location_code': loc.code,
                'location_name': loc.name,
                'revenue': str(loc_rev),
                'transactions': loc_sales.count()
            })

        # By Payment Method
        payments_breakdown = Payment.objects.filter(sale__in=sales_qs).values('method').annotate(
            total_collected=Sum('base_amount'),
            count=Count('id')
        )

        return Response({
            'date': date_str,
            'total_revenue': str(total_revenue),
            'transactions_count': transactions_count,
            'outlets': outlet_breakdown,
            'payments': list(payments_breakdown)
        })


class StockValuationView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        location_id = request.query_params.get('location')

        qs = Inventory.objects.select_related('product', 'location')
        if location_id:
            qs = qs.filter(location_id=location_id)

        location_stats = {}
        total_cost_val = Decimal('0.0000')
        total_retail_val = Decimal('0.0000')

        for item in qs:
            qty = item.quantity_on_hand
            cost_val = qty * item.product.cost_price
            retail_val = qty * item.product.retail_price

            loc_code = item.location.code
            if loc_code not in location_stats:
                location_stats[loc_code] = {
                    'location_name': item.location.name,
                    'total_cost': Decimal('0.0000'),
                    'total_retail': Decimal('0.0000'),
                    'items_count': 0
                }

            location_stats[loc_code]['total_cost'] += cost_val
            location_stats[loc_code]['total_retail'] += retail_val
            location_stats[loc_code]['items_count'] += 1

            total_cost_val += cost_val
            total_retail_val += retail_val

        formatted_outlets = []
        for code, stat in location_stats.items():
            formatted_outlets.append({
                'location_code': code,
                'location_name': stat['location_name'],
                'cost_valuation': str(stat['total_cost'].quantize(Decimal('0.01'))),
                'retail_valuation': str(stat['total_retail'].quantize(Decimal('0.01'))),
                'potential_margin': str((stat['total_retail'] - stat['total_cost']).quantize(Decimal('0.01'))),
                'items_count': stat['items_count']
            })

        return Response({
            'total_cost_valuation': str(total_cost_val.quantize(Decimal('0.01'))),
            'total_retail_valuation': str(total_retail_val.quantize(Decimal('0.01'))),
            'overall_potential_margin': str((total_retail_val - total_cost_val).quantize(Decimal('0.01'))),
            'by_location': formatted_outlets
        })


class LowStockAlertView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        low_stock_items = Inventory.objects.filter(
            quantity_on_hand__lte=F('reorder_level')
        ).select_related('product', 'product__unit', 'location')

        results = []
        for item in low_stock_items:
            results.append({
                'product_id': str(item.product.id),
                'product_name': item.product.name,
                'product_sku': item.product.sku,
                'location_name': item.location.name,
                'location_code': item.location.code,
                'quantity_on_hand': str(item.quantity_on_hand),
                'reorder_level': str(item.reorder_level),
                'unit': item.product.unit.short_code
            })

        return Response({
            'count': len(results),
            'results': results
        })



