import io
import csv
from pathlib import Path
from decimal import Decimal
from django.conf import settings
from django.http import HttpResponse
from rest_framework.views import APIView
from apps.core.permissions import IsManagerOrAdmin
from rest_framework import permissions
import openpyxl
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from reportlab.lib.units import mm
from reportlab.lib.colors import HexColor, white
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader, simpleSplit

from apps.sales.models import Sale, SaleItem, SaleStatus
from apps.inventory.models import Inventory
from apps.expenses.models import Expense
from apps.cash_sessions.models import CashSession
from apps.customers.models import Customer
from apps.suppliers.models import Supplier
from apps.purchases.models import Purchase

class ExportSalesExcelView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        wb = openpyxl.Workbook()
        ws = wb.active
        ws.title = "Sales Report"

        # Headers
        headers = [
            "Receipt Number", "Date & Time", "Outlet", "Cashier",
            "Customer", "Subtotal ($)", "Tax ($)", "Total Amount ($)",
            "Amount Paid ($)", "Change ($)", "Status"
        ]
        ws.append(headers)

        header_font = Font(name="Calibri", size=11, bold=True, color="FFFFFF")
        header_fill = PatternFill(start_color="1E3A2F", end_color="1E3A2F", fill_type="solid")
        for col_num in range(1, len(headers) + 1):
            cell = ws.cell(row=1, column=col_num)
            cell.font = header_font
            cell.fill = header_fill
            cell.alignment = Alignment(horizontal="center", vertical="center")

        sales = Sale.objects.all().select_related('location', 'cashier', 'customer').order_by('-created_at')
        for s in sales:
            ws.append([
                s.receipt_number,
                s.created_at.strftime('%Y-%m-%d %H:%M'),
                s.location.name,
                s.cashier.username,
                s.customer.name if s.customer else "Walk-in",
                float(s.subtotal_amount),
                float(s.tax_amount),
                float(s.total_amount),
                float(s.amount_paid),
                float(s.change_returned),
                s.status
            ])

        # Adjust column widths
        for col in ws.columns:
            max_len = max(len(str(cell.value or '')) for cell in col)
            col_letter = openpyxl.utils.get_column_letter(col[0].column)
            ws.column_dimensions[col_letter].width = max(max_len + 3, 12)

        output = io.BytesIO()
        wb.save(output)
        output.seek(0)

        response = HttpResponse(
            output.getvalue(),
            content_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        )
        response['Content-Disposition'] = 'attachment; filename="prime_choice_sales_export.xlsx"'
        return response


class ExportInventoryExcelView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        wb = openpyxl.Workbook()
        ws = wb.active
        ws.title = "Inventory Valuation"

        headers = [
            "Location", "Product SKU", "Product Name", "Category",
            "Unit", "Cost Price ($)", "Retail Price ($)", "Stock on Hand",
            "Reorder Level", "Total Cost Value ($)", "Total Retail Value ($)"
        ]
        ws.append(headers)

        header_font = Font(name="Calibri", size=11, bold=True, color="FFFFFF")
        header_fill = PatternFill(start_color="15803D", end_color="15803D", fill_type="solid")
        for col_num in range(1, len(headers) + 1):
            cell = ws.cell(row=1, column=col_num)
            cell.font = header_font
            cell.fill = header_fill
            cell.alignment = Alignment(horizontal="center", vertical="center")

        inv_items = Inventory.objects.all().select_related(
            'location', 'product', 'product__category', 'product__unit'
        ).order_by('location__name', 'product__name')

        for item in inv_items:
            qty = float(item.quantity_on_hand)
            cost = float(item.product.cost_price)
            retail = float(item.product.retail_price)
            ws.append([
                item.location.name,
                item.product.sku,
                item.product.name,
                item.product.category.name,
                item.product.unit.short_code,
                cost,
                retail,
                qty,
                float(item.reorder_level),
                round(qty * cost, 2),
                round(qty * retail, 2)
            ])

        for col in ws.columns:
            max_len = max(len(str(cell.value or '')) for cell in col)
            col_letter = openpyxl.utils.get_column_letter(col[0].column)
            ws.column_dimensions[col_letter].width = max(max_len + 3, 12)

        output = io.BytesIO()
        wb.save(output)
        output.seek(0)

        response = HttpResponse(
            output.getvalue(),
            content_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        )
        response['Content-Disposition'] = 'attachment; filename="prime_choice_inventory_report.xlsx"'
        return response


class ExportGrossProfitExcelView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        items = SaleItem.objects.filter(
            sale__status=SaleStatus.COMPLETED,
        ).select_related('sale', 'sale__location', 'product')
        start = request.query_params.get('start')
        end = request.query_params.get('end')
        department = request.query_params.get('department')
        if start:
            items = items.filter(sale__created_at__date__gte=start)
        if end:
            items = items.filter(sale__created_at__date__lt=end)
        if department and department != 'All':
            items = items.filter(sale__location__department=department)

        rows = {}
        for item in items:
            sale = item.sale
            discount_factor = (
                (sale.subtotal_amount - sale.discount_amount) / sale.subtotal_amount
                if sale.subtotal_amount else Decimal('1')
            )
            revenue = item.unit_sale_price * item.quantity * discount_factor
            cost = item.unit_cost_price * item.quantity
            row = rows.setdefault(str(item.product_id), {
                'sku': item.product.sku, 'name': item.product.name,
                'quantity': Decimal('0'), 'revenue': Decimal('0'),
                'cost': Decimal('0'),
            })
            row['quantity'] += item.quantity
            row['revenue'] += revenue
            row['cost'] += cost

        wb = openpyxl.Workbook()
        ws = wb.active
        ws.title = 'Gross Profit'
        headers = [
            'Product SKU', 'Product Name', 'Quantity Sold', 'Net Sales ($)',
            'Cost of Goods ($)', 'Gross Profit ($)', 'Gross Margin (%)',
        ]
        ws.append(headers)
        header_fill = PatternFill(start_color='7C3AED', end_color='7C3AED', fill_type='solid')
        for cell in ws[1]:
            cell.font = Font(name='Calibri', size=11, bold=True, color='FFFFFF')
            cell.fill = header_fill
            cell.alignment = Alignment(horizontal='center')

        total_revenue = Decimal('0')
        total_cost = Decimal('0')
        ordered = sorted(rows.values(), key=lambda row: row['revenue'] - row['cost'], reverse=True)
        for row in ordered:
            profit = row['revenue'] - row['cost']
            margin = profit / row['revenue'] * 100 if row['revenue'] else Decimal('0')
            total_revenue += row['revenue']
            total_cost += row['cost']
            ws.append([
                row['sku'], row['name'], float(row['quantity']),
                round(float(row['revenue']), 2), round(float(row['cost']), 2),
                round(float(profit), 2), round(float(margin), 2),
            ])
        total_profit = total_revenue - total_cost
        total_margin = total_profit / total_revenue * 100 if total_revenue else Decimal('0')
        ws.append([])
        ws.append([
            '', 'TOTAL', '', round(float(total_revenue), 2),
            round(float(total_cost), 2), round(float(total_profit), 2),
            round(float(total_margin), 2),
        ])
        for cell in ws[ws.max_row]:
            cell.font = Font(bold=True)
        for column in ws.columns:
            width = max(len(str(cell.value or '')) for cell in column) + 3
            ws.column_dimensions[openpyxl.utils.get_column_letter(column[0].column)].width = max(width, 14)

        output = io.BytesIO()
        wb.save(output)
        response = HttpResponse(
            output.getvalue(),
            content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        )
        response['Content-Disposition'] = 'attachment; filename="prime_choice_gross_profit.xlsx"'
        return response


class ExportManagementReportExcelView(APIView):
    permission_classes = [IsManagerOrAdmin]

    def get(self, request):
        report_type = request.query_params.get('type', '')
        start = request.query_params.get('start')
        end = request.query_params.get('end')
        department = request.query_params.get('department')
        wb = openpyxl.Workbook()
        ws = wb.active

        if report_type == 'expenses':
            ws.title = 'Operating Expenses'
            headers = ['Date', 'Reference', 'Description', 'Category', 'Location', 'Payment Method', 'Amount ($)']
            queryset = Expense.objects.select_related('location').order_by('-date', '-created_at')
            if start: queryset = queryset.filter(date__gte=start)
            if end: queryset = queryset.filter(date__lt=end)
            if department and department != 'All': queryset = queryset.filter(location__department=department)
            rows = [[e.date, e.receipt_voucher, e.title, e.get_category_display(), e.location.name, e.payment_method, float(e.amount)] for e in queryset]
        elif report_type == 'purchases':
            ws.title = 'Purchases'
            headers = ['PO Number', 'Date', 'Supplier', 'Destination', 'Status', 'Item Lines', 'Total Cost ($)']
            queryset = Purchase.objects.select_related('supplier', 'destination_location').prefetch_related('items').order_by('-created_at')
            if start: queryset = queryset.filter(created_at__date__gte=start)
            if end: queryset = queryset.filter(created_at__date__lt=end)
            if department and department != 'All': queryset = queryset.filter(destination_location__department=department)
            rows = [[p.po_number, (p.received_at or p.created_at).strftime('%Y-%m-%d %H:%M'), p.supplier.name, p.destination_location.name, p.status, p.items.count(), float(p.total_cost)] for p in queryset]
        elif report_type == 'credit':
            ws.title = 'Customer Credit'
            headers = ['Customer', 'Phone', 'Credit Limit ($)', 'Outstanding ($)', 'Available ($)', 'Utilization (%)']
            queryset = Customer.objects.filter(current_balance__gt=0).order_by('-current_balance')
            rows = []
            for customer in queryset:
                available = max(Decimal('0'), customer.credit_limit - customer.current_balance)
                utilization = customer.current_balance / customer.credit_limit * 100 if customer.credit_limit else Decimal('0')
                rows.append([customer.name, customer.phone, float(customer.credit_limit), float(customer.current_balance), float(available), round(float(utilization), 2)])
        elif report_type == 'suppliers':
            ws.title = 'Supplier Payables'
            headers = ['Supplier Code', 'Supplier', 'Contact Person', 'Phone', 'Email', 'Balance Owed ($)', 'Active']
            queryset = Supplier.objects.filter(balance__gt=0).order_by('-balance')
            rows = [[s.code, s.name, s.contact_person, s.phone, s.email, float(s.balance), 'Yes' if s.is_active else 'No'] for s in queryset]
        elif report_type == 'cashiers':
            ws.title = 'Cashier Performance'
            headers = ['Cashier', 'Sales ($)', 'Transactions', 'Shifts', 'Absolute Variance ($)']
            sales = Sale.objects.filter(status=SaleStatus.COMPLETED).select_related('cashier', 'location')
            sessions = CashSession.objects.select_related('operator', 'location')
            if start:
                sales = sales.filter(created_at__date__gte=start)
                sessions = sessions.filter(opened_at__date__gte=start)
            if end:
                sales = sales.filter(created_at__date__lt=end)
                sessions = sessions.filter(opened_at__date__lt=end)
            if department and department != 'All':
                sales = sales.filter(location__department=department)
                sessions = sessions.filter(location__department=department)
            data = {}
            for sale in sales:
                name = sale.cashier.username if sale.cashier_id else 'Deleted cashier'
                row = data.setdefault(name, {'sales': Decimal('0'), 'transactions': 0, 'shifts': 0, 'variance': Decimal('0')})
                row['sales'] += sale.total_amount
                row['transactions'] += 1
            for session in sessions:
                name = session.operator.username if session.operator_id else 'Deleted cashier'
                row = data.setdefault(name, {'sales': Decimal('0'), 'transactions': 0, 'shifts': 0, 'variance': Decimal('0')})
                row['shifts'] += 1
                row['variance'] += abs(session.variance or Decimal('0'))
            rows = [[name, float(values['sales']), values['transactions'], values['shifts'], float(values['variance'])] for name, values in sorted(data.items(), key=lambda item: item[1]['sales'], reverse=True)]
        else:
            return HttpResponse('Unknown report type', status=400)

        ws.append(headers)
        fill = PatternFill(start_color='087443', end_color='087443', fill_type='solid')
        for cell in ws[1]:
            cell.font = Font(bold=True, color='FFFFFF')
            cell.fill = fill
        for row in rows:
            ws.append(row)
        for column in ws.columns:
            width = max(len(str(cell.value or '')) for cell in column) + 3
            ws.column_dimensions[openpyxl.utils.get_column_letter(column[0].column)].width = max(width, 13)
        output = io.BytesIO()
        wb.save(output)
        response = HttpResponse(output.getvalue(), content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
        response['Content-Disposition'] = f'attachment; filename="prime_choice_{report_type}_report.xlsx"'
        return response


class ExportReceiptPdfView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, receipt_number):
        sales = Sale.objects.filter(receipt_number=receipt_number).select_related(
            'location', 'cashier', 'customer'
        ).prefetch_related('items__product', 'payments').first()

        if request.user.role == 'CASHIER':
            sales = Sale.objects.filter(receipt_number=receipt_number, cashier=request.user).select_related(
                'location', 'cashier', 'customer'
            ).prefetch_related('items__product', 'payments').first()

        sale = sales
        if sale is None:
            return HttpResponse("Receipt not found", status=404)

        width = 80 * mm
        left = 4 * mm
        right = width - left
        text_width = width - 2 * left
        rows = []

        def add(text, *, bold=False, size=8, gap=1.5 * mm, right_text=None, highlight=False):
            font = 'Helvetica-Bold' if bold else 'Helvetica'
            lines = simpleSplit(str(text), font, size, text_width - (5 * mm if highlight else 0))
            rows.append(('text', lines or [''], font, size, right_text, highlight))
            if gap:
                rows.append(('space', gap))

        def divider():
            rows.append(('divider',))
            rows.append(('space', 2 * mm))

        add(f'Receipt  {sale.receipt_number}', bold=True, size=8, gap=1 * mm)
        add(sale.created_at.strftime('%d %b %Y  %H:%M'), size=7.5, gap=1 * mm)
        add(f"Cashier: {sale.cashier.get_full_name() or sale.cashier.username}", size=7.5, gap=1 * mm)
        add(f"Customer: {sale.customer.name if sale.customer else 'Walk-in'}", size=7.5, gap=2 * mm)
        divider()
        if sale.status == 'VOIDED':
            add('*** VOIDED RECEIPT ***', bold=True, size=10, gap=2 * mm)
            if sale.void_reason:
                add(f'Reason: {sale.void_reason}', size=7.5, gap=2 * mm)
        for item in sale.items.all():
            add(item.product.name, bold=True, size=8, gap=0.5 * mm)
            add(f'{item.quantity:g} {item.product.unit.short_code} x ${item.unit_sale_price:.2f}', size=7, gap=2 * mm, right_text=f'${item.line_total:.2f}')
        divider()
        add('Subtotal', size=7.5, gap=1 * mm, right_text=f'${sale.subtotal_amount:.2f}')
        if sale.discount_amount:
            add('Discount', size=7.5, gap=1 * mm, right_text=f'-${sale.discount_amount:.2f}')
        if sale.tax_amount:
            add('Tax / VAT', size=7.5, gap=1 * mm, right_text=f'${sale.tax_amount:.2f}')
        add('TOTAL USD', bold=True, size=10, gap=2.5 * mm, right_text=f'${sale.total_amount:.2f}', highlight=True)
        for payment in sale.payments.all():
            add(payment.get_method_display(), size=7.5, gap=1 * mm, right_text=f'{payment.currency} {payment.amount:.2f}')
        add('Paid (USD)', size=7.5, gap=1 * mm, right_text=f'${sale.amount_paid:.2f}')
        add('Change (USD)', size=7.5, gap=2 * mm, right_text=f'${sale.change_returned:.2f}')
        divider()
        add('Thank you for shopping with us!', bold=True, size=7.5, gap=0)

        location_lines = simpleSplit('MAIN BRANCH', 'Helvetica-Bold', 8, text_width - 8 * mm)
        address_lines = simpleSplit(
            '2359 Kuwadzana 4 55th Street',
            'Helvetica',
            7,
            text_width - 8 * mm,
        )
        phone_lines = simpleSplit('Tel: +263 77 460 5197', 'Helvetica', 7, text_width - 8 * mm)
        header_height = (43 + (len(location_lines) + len(address_lines) + len(phone_lines)) * 3.5) * mm
        body_height = sum(
            len(row[1]) * row[3] * 1.45 if row[0] == 'text'
            else row[1] if row[0] == 'space'
            else 3 * mm
            for row in rows
        )
        height = max(75 * mm, header_height + body_height + 12 * mm)
        buffer = io.BytesIO()
        pdf = canvas.Canvas(buffer, pagesize=(width, height), pageCompression=1)
        pdf.setFillColor(white)
        pdf.setStrokeColor(HexColor('#d1d5db'))
        pdf.roundRect(left, height - header_height - 3 * mm, text_width, header_height, 2 * mm, fill=1, stroke=1)

        logo_path = Path(settings.BASE_DIR).parent / 'assets' / 'images' / 'primechoice.jpg'
        if logo_path.exists():
            logo = ImageReader(str(logo_path))
            logo_width = 22 * mm
            logo_height = 15 * mm
            pdf.drawImage(
                logo,
                (width - logo_width) / 2,
                height - 20 * mm,
                width=logo_width,
                height=logo_height,
                preserveAspectRatio=True,
                anchor='c',
                mask='auto',
            )

        pdf.setFillColor(HexColor('#111827'))
        pdf.setFont('Helvetica-Bold', 14)
        pdf.drawCentredString(width / 2, height - 26 * mm, 'PRIME CHOICE')
        pdf.setFillColor(HexColor('#6b7280'))
        pdf.setFont('Helvetica-Bold', 6.5)
        pdf.drawCentredString(width / 2, height - 30 * mm, 'GROCERY  |  BUTCHERY  |  RETAIL')
        pdf.setFillColor(HexColor('#111827'))
        pdf.setFont('Helvetica-Bold', 8)
        y = height - 35 * mm
        for line in location_lines:
            pdf.drawCentredString(width / 2, y, line)
            y -= 3.5 * mm
        pdf.setFont('Helvetica', 7)
        for line in address_lines:
            pdf.drawCentredString(width / 2, y, line)
            y -= 3.5 * mm
        for line in phone_lines:
            pdf.drawCentredString(width / 2, y, line)
            y -= 3.5 * mm
        y = height - header_height - 7 * mm
        for row in rows:
            if row[0] == 'space':
                y -= row[1]
                continue
            if row[0] == 'divider':
                pdf.setStrokeColor(HexColor('#9ca3af'))
                pdf.setDash(2, 2)
                pdf.line(left, y, right, y)
                pdf.setDash()
                y -= 1 * mm
                continue
            _, lines, font, size, right_text, highlight = row
            if highlight:
                pdf.setFillColor(HexColor('#e8f5ee'))
                pdf.roundRect(left, y - size - 2 * mm, text_width, size + 5 * mm, 1.5 * mm, fill=1, stroke=0)
                pdf.setFillColor(HexColor('#075b38'))
                pdf.setFont(font, size)
                pdf.drawString(left + 2.5 * mm, y - size + 0.5 * mm, lines[0])
                if right_text:
                    pdf.drawRightString(right - 2.5 * mm, y - size + 0.5 * mm, right_text)
                y -= size + 6 * mm
                continue
            pdf.setFont(font, size)
            for line in lines:
                pdf.setFillColor(HexColor('#475569'))
                pdf.drawString(left, y, line)
                y -= size * 1.35
            if right_text:
                pdf.setFont('Helvetica-Bold', size)
                pdf.drawRightString(right, y + size * 1.35, right_text)
        pdf.showPage()
        pdf.save()
        buffer.seek(0)

        response = HttpResponse(buffer.getvalue(), content_type='application/pdf')
        response['Content-Disposition'] = f'attachment; filename="receipt_{sale.receipt_number}.pdf"'
        return response



