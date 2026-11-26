import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/billing_models.dart';

/// The printed bill for the patient: plain, A4, same content as web's
/// `BillPrintLayout`. Opens the system print / share sheet.
class BillPdf {
  static Future<void> printBill(Bill bill, {String? printedBy}) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
    final date = DateFormat('d MMM yyyy, h:mm a');
    final dateOnly = DateFormat('d MMM yyyy');

    pw.TextStyle style({bool strong = false, double size = 11}) =>
        pw.TextStyle(font: strong ? bold : regular, fontSize: size);

    pw.Widget row(String left, String right, {bool strong = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(child: pw.Text(left, style: style(strong: strong))),
              pw.Text(right, style: style(strong: strong)),
            ],
          ),
        );

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(bill.clinicName ?? 'Clinic', style: style(strong: true, size: 18)),
                  if (bill.branchName != null) pw.Text(bill.branchName!, style: style()),
                  if (bill.branchAddress != null) pw.Text(bill.branchAddress!, style: style()),
                  if (bill.branchPhone != null) pw.Text(bill.branchPhone!, style: style()),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('BILL', style: style(strong: true, size: 16)),
                  pw.Text('No. ${bill.billNumber}', style: style()),
                  if (bill.createdAt != null)
                    pw.Text('Date: ${dateOnly.format(bill.createdAt!)}', style: style()),
                  if (!bill.isOpen) pw.Text('CANCELLED', style: style(strong: true)),
                ],
              ),
            ],
          ),
          pw.Divider(thickness: 1.5),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('PATIENT', style: style(size: 9)),
                    pw.Text(bill.patientName ?? '—', style: style(strong: true)),
                    if (bill.patientSerial != null)
                      pw.Text('File no. ${bill.patientSerial}', style: style()),
                    if (bill.patientPhone != null) pw.Text(bill.patientPhone!, style: style()),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('VISIT', style: style(size: 9)),
                    pw.Text(
                        bill.appointmentDate == null ? '—' : date.format(bill.appointmentDate!),
                        style: style()),
                    if (bill.doctorName != null) pw.Text('Dr. ${bill.doctorName}', style: style()),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          row('Description', 'Amount', strong: true),
          pw.Divider(),
          ...bill.lines
              .where((line) => !line.voided)
              .map((line) => row(line.name, formatMoney(line.amount))),
          if (bill.adjustmentLabel != null)
            row(bill.adjustmentLabel!, '−${formatMoney(bill.discountTotal)}'),
          pw.Divider(),
          row('Total', formatMoney(bill.total), strong: true),
          row('Paid', formatMoney(bill.netPaid)),
          row(bill.balanceDue < 0 ? 'Overpaid' : 'Balance due',
              formatMoney(bill.balanceDue.abs()),
              strong: true),
          if (bill.payments.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text('Payments', style: style(strong: true)),
            ...bill.payments.map((payment) => row(
                  '${payment.at == null ? '' : '${date.format(payment.at!)} · '}'
                  '${payment.isRefund ? 'Refund' : 'Payment'} · '
                  '${paymentStageLabels[payment.stage] ?? payment.stage} · '
                  '${payment.paymentMethodTitle ?? '—'}',
                  '${payment.isRefund ? '−' : ''}${formatMoney(payment.amount)}',
                )),
          ],
          pw.SizedBox(height: 24),
          pw.Divider(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Status: ${paymentStatusLabels[bill.paymentStatus] ?? bill.paymentStatus}',
                  style: style(size: 9)),
              pw.Text(
                  'Printed${printedBy == null ? '' : ' by $printedBy'} at ${date.format(DateTime.now())}',
                  style: style(size: 9)),
            ],
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => doc.save(),
      name: 'Bill_${bill.billNumber}.pdf',
    );
  }
}
