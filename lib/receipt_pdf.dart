import 'dart:convert';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'models.dart';

const _brand = PdfColor.fromInt(0xFF176B63);
const _brandPale = PdfColor.fromInt(0xFFEAF3F1);
const _ink = PdfColor.fromInt(0xFF203331);
const _muted = PdfColor.fromInt(0xFF687774);
const _line = PdfColor.fromInt(0xFFE2E9E7);

Future<void> printSaleReceipt(Sale sale, ShopProfile? shop) async {
  final document = pw.Document();
  final logo = _readLogo(shop?.logoBase64 ?? '');
  final shopName = shop?.name.trim().isNotEmpty == true
      ? shop!.name.trim()
      : 'Hardware Hub';
  final paidInFull = sale.due <= 0;

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(38, 34, 38, 38),
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
      ),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _line)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Thank you for shopping at $shopName',
              style: const pw.TextStyle(color: _muted, fontSize: 9),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(color: _muted, fontSize: 9),
            ),
          ],
        ),
      ),
      build: (context) => [
        _shopHeader(shop, shopName, logo),
        pw.SizedBox(height: 22),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'SALES INVOICE',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    paidInFull ? 'Payment received in full' : 'Payment pending',
                    style: const pw.TextStyle(color: _muted, fontSize: 10),
                  ),
                ],
              ),
            ),
            _statusPill(paidInFull ? 'PAID' : 'BALANCE DUE', paidInFull),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(
              child: _infoCard('BILL TO', [
                sale.customer,
                if ((sale.customer.trim().toLowerCase() == 'walk-in'))
                  'Walk-in customer',
              ]),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: _infoCard('INVOICE DETAILS', [
                'Invoice no.  ${sale.number}',
                'Date  ${_receiptDate(sale.createdAt)}',
                'Payment  ${sale.paymentMethod}',
              ]),
            ),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text(
          'ITEMS',
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: _muted,
            letterSpacing: 1,
          ),
        ),
        pw.SizedBox(height: 8),
        _itemsTable(sale.lines),
        pw.SizedBox(height: 18),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(9),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'PAYMENT SUMMARY',
                      style: pw.TextStyle(
                        color: _muted,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: .7,
                      ),
                    ),
                    pw.SizedBox(height: 9),
                    _summaryRow('Payment method', sale.paymentMethod),
                    if (sale.paymentMethod == 'Cash')
                      _summaryRow('Cash received', _money(sale.received)),
                    _summaryRow('Amount paid', _money(sale.paid)),
                    if (sale.paymentMethod == 'Cash')
                      _summaryRow('Change given', _money(sale.change)),
                    if (sale.due > 0)
                      _summaryRow(
                        'Balance due',
                        _money(sale.due),
                        strong: true,
                      ),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 16),
            pw.SizedBox(
              width: 210,
              child: pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: _brandPale,
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(color: _line),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Text(
                      'TOTAL PAYABLE',
                      style: pw.TextStyle(
                        color: _muted,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: .7,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      _money(sale.total),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        color: _brand,
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 7),
                    pw.Divider(color: _line),
                    _summaryRow('Items', '${sale.lines.length}'),
                    _summaryRow('Invoice status', paidInFull ? 'Paid' : 'Due'),
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 26),
        pw.Center(
          child: pw.Column(
            children: [
              pw.Text(
                'Thank you for your purchase!',
                style: pw.TextStyle(
                  color: _brand,
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Please keep this invoice for your records.',
                style: const pw.TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  await Printing.layoutPdf(
    name: '${sale.number}.pdf',
    onLayout: (_) => document.save(),
  );
}

pw.Widget _shopHeader(
  ShopProfile? shop,
  String shopName,
  pw.MemoryImage? logo,
) {
  final details = <String>[
    if ((shop?.address ?? '').trim().isNotEmpty) shop!.address.trim(),
    if ((shop?.phone ?? '').trim().isNotEmpty) 'Phone: ${shop!.phone.trim()}',
    if ((shop?.email ?? '').trim().isNotEmpty) 'Email: ${shop!.email.trim()}',
    if ((shop?.gstin ?? '').trim().isNotEmpty) 'GSTIN: ${shop!.gstin.trim()}',
  ];
  return pw.Container(
    padding: const pw.EdgeInsets.all(19),
    decoration: pw.BoxDecoration(
      color: _brand,
      borderRadius: pw.BorderRadius.circular(12),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (logo != null) ...[
          pw.Container(
            width: 62,
            height: 62,
            padding: const pw.EdgeInsets.all(5),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          ),
          pw.SizedBox(width: 14),
        ],
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                shopName,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 21,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if ((shop?.owner ?? '').trim().isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Text(
                  'Managed by ${shop!.owner.trim()}',
                  style: const pw.TextStyle(
                    color: PdfColors.grey200,
                    fontSize: 9,
                  ),
                ),
              ],
              if (details.isNotEmpty) ...[
                pw.SizedBox(height: 8),
                for (final detail in details)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 2),
                    child: pw.Text(
                      detail,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

pw.Widget _statusPill(String label, bool paid) => pw.Container(
  padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
  decoration: pw.BoxDecoration(
    color: paid ? _brandPale : const PdfColor.fromInt(0xFFFFF1DB),
    borderRadius: pw.BorderRadius.circular(20),
  ),
  child: pw.Text(
    label,
    style: pw.TextStyle(
      color: paid ? _brand : const PdfColor.fromInt(0xFF9B6513),
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: .5,
    ),
  ),
);

pw.Widget _infoCard(String heading, List<String> lines) => pw.Container(
  padding: const pw.EdgeInsets.all(13),
  decoration: pw.BoxDecoration(
    border: pw.Border.all(color: _line),
    borderRadius: pw.BorderRadius.circular(9),
  ),
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        heading,
        style: pw.TextStyle(
          color: _muted,
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: .8,
        ),
      ),
      pw.SizedBox(height: 7),
      for (var i = 0; i < lines.length; i++)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.Text(
            lines[i],
            style: pw.TextStyle(
              color: i == 0 ? _ink : _muted,
              fontSize: i == 0 ? 10 : 9,
              fontWeight: i == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
    ],
  ),
);

pw.Widget _itemsTable(List<SaleLine> lines) => pw.Table(
  border: pw.TableBorder(
    horizontalInside: const pw.BorderSide(color: _line, width: .6),
    bottom: const pw.BorderSide(color: _line, width: .8),
  ),
  columnWidths: const {
    0: pw.FixedColumnWidth(32),
    1: pw.FlexColumnWidth(4.4),
    2: pw.FlexColumnWidth(1.25),
    3: pw.FlexColumnWidth(1.6),
    4: pw.FlexColumnWidth(1.65),
  },
  children: [
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: _brand),
      children: [
        _tableHead('#'),
        _tableHead('PRODUCT'),
        _tableHead('QTY'),
        _tableHead('RATE'),
        _tableHead('AMOUNT', right: true),
      ],
    ),
    for (var i = 0; i < lines.length; i++)
      pw.TableRow(
        decoration: pw.BoxDecoration(
          color: i.isEven ? PdfColors.white : PdfColors.grey100,
        ),
        children: [
          _cell('${i + 1}'),
          _cell(lines[i].name, strong: true),
          _cell('${_number(lines[i].quantity)} ${lines[i].unit}'),
          _cell(_money(lines[i].price)),
          _cell(_money(lines[i].total), right: true, strong: true),
        ],
      ),
  ],
);

pw.Widget _tableHead(String text, {bool right = false}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 11),
  child: pw.Text(
    text,
    textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
    style: pw.TextStyle(
      color: PdfColors.white,
      fontSize: 8,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: .3,
    ),
  ),
);

pw.Widget _cell(String text, {bool right = false, bool strong = false}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: pw.Text(
        text,
        textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          color: strong ? _ink : _muted,
          fontSize: 9,
          fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );

pw.Widget _summaryRow(String label, String value, {bool strong = false}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                color: strong ? _ink : _muted,
                fontSize: 9,
                fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            value,
            style: pw.TextStyle(
              color: strong ? _ink : _muted,
              fontSize: 9,
              fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );

pw.MemoryImage? _readLogo(String encoded) {
  if (encoded.isEmpty) return null;
  try {
    return pw.MemoryImage(base64Decode(encoded));
  } catch (_) {
    return null;
  }
}

String _money(double value) => 'Rs. ${value.toStringAsFixed(2)}';

String _number(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

String _receiptDate(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
