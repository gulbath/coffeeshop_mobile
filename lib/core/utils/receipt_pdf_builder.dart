import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../features/pos/domain/entities/pos_entities.dart';
import 'format_rupiah.dart';

class ReceiptPdfBuilder {
  const ReceiptPdfBuilder._();

  static Future<Uint8List> buildPdfBytes(DigitalReceipt receipt) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(14),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                receipt.shopName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (receipt.shopAddress.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  receipt.shopAddress,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ],
              if (receipt.shopPhone.isNotEmpty) ...[
                pw.SizedBox(height: 1),
                pw.Text(
                  receipt.shopPhone,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ],
              if (receipt.receiptHeader.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  receipt.receiptHeader,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontStyle: pw.FontStyle.italic,
                  ),
                ),
              ],
              pw.Divider(thickness: 0.8),
              _metaRow('Invoice', receipt.invoiceNumber),
              _metaRow('Tanggal', FormatRupiah.formatDateTime(receipt.createdAt)),
              _metaRow('Kasir', receipt.workerName),
              _metaRow('Metode', receipt.paymentMethod.label),
              _metaRow('Status', receipt.status.label),
              pw.Divider(thickness: 0.8),
              for (final item in receipt.items) ...[
                pw.Text(
                  item.productName,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${item.quantity} x ${FormatRupiah.format(item.unitPrice)}',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      FormatRupiah.format(item.subtotal),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
              ],
              pw.Divider(thickness: 0.8),
              _totalRow('Subtotal', FormatRupiah.format(receipt.subtotal)),
              if (receipt.discountAmount > 0)
                _totalRow(
                  'Diskon',
                  '-${FormatRupiah.format(receipt.discountAmount)}',
                ),
              if (receipt.taxAmount > 0)
                _totalRow('Pajak', FormatRupiah.format(receipt.taxAmount)),
              pw.SizedBox(height: 3),
              _totalRow(
                'TOTAL',
                FormatRupiah.format(receipt.totalAmount),
                isBold: true,
              ),
              if (receipt.paymentMethod == PaymentMethod.cash &&
                  receipt.amountReceived != null) ...[
                pw.SizedBox(height: 3),
                _totalRow(
                  'Diterima',
                  FormatRupiah.format(receipt.amountReceived!),
                ),
                _totalRow(
                  'Kembalian',
                  FormatRupiah.format(receipt.changeAmount ?? 0),
                ),
              ],
              pw.Divider(thickness: 0.8),
              if (receipt.receiptFooter.isNotEmpty)
                pw.Text(
                  receipt.receiptFooter,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _metaRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
          pw.Text(value, style: const pw.TextStyle(fontSize: 8)),
        ],
      ),
    );
  }

  static pw.Widget _totalRow(
    String label,
    String value, {
    bool isBold = false,
  }) {
    final style = pw.TextStyle(
      fontSize: isBold ? 10 : 8.5,
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }
}
