import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/features/purchases/receipts/retailer_templates.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:flutter_test/flutter_test.dart';

/// The receipt parser, against the layouts the major US retailers actually
/// produce: order-confirmation emails, invoice PDFs and till slips as OCR
/// reads them. Each fixture is written the way the text arrives — one field
/// per line for emails, columns flattened for PDFs, codes and tax flags left
/// in for till slips.
void main() {
  final today = CalendarDate(2026, 12, 1);
  ParsedReceipt parse(String text) => parseReceipt(text, today: today);
  List<String> names(ParsedReceipt r) => [for (final i in r.items) i.name];

  group('Amazon', () {
    test('order-confirmation email: name, quantity and price on own lines', () {
      final r = parse('''
amazon.com
Hello Alex,
Thank you for shopping with us.
Order #112-4567890-1234567
Ordered on November 28, 2026
Arriving Friday, December 4, 2026
Anker Nano Charger 30W USB-C
Quantity: 1
\$19.99
Logitech MX Master 3S Wireless Mouse
Sold by: Amazon.com Services LLC
Quantity: 2
\$198.00
Item Subtotal: \$217.99
Shipping & Handling: \$0.00
Estimated tax: \$15.26
Order Total: \$233.25
''');

      expect(r.store, 'Amazon');
      expect(r.orderNumber, '112-4567890-1234567');
      expect(r.date, CalendarDate(2026, 11, 28));
      // Under "Arriving": bought, not yet delivered.
      expect(r.items, const [
        ParsedReceiptItem(
          name: 'Anker Nano Charger 30W USB-C',
          priceCents: 1999,
          awaitingDelivery: true,
        ),
        ParsedReceiptItem(
          name: 'Logitech MX Master 3S Wireless Mouse',
          quantity: 2,
          priceCents: 19800,
          awaitingDelivery: true,
        ),
      ]);
      expect(r.preset!.returnWindowDays, 30);
    });

    test('invoice PDF: "1 of:" rows with the price on the same line', () {
      final r = parse('''
Final Details for Order #113-1111111-2222222
Order Placed: October 3, 2026
Amazon.com order number: 113-1111111-2222222
Items Ordered Price
1 of: Kindle Paperwhite (16 GB) - Black \$149.99
Sold by: Amazon.com Services LLC
Condition: New
2 of: AmazonBasics AA Batteries 8-Pack \$12.98
Shipping Address:
Item(s) Subtotal: \$162.97
Grand Total: \$174.38
Payment Method: Visa ending in 1234
''');

      expect(r.store, 'Amazon');
      expect(r.date, CalendarDate(2026, 10, 3));
      expect(names(r), [
        'Kindle Paperwhite (16 GB) - Black',
        'AmazonBasics AA Batteries 8-Pack',
      ]);
      expect(r.items[1].quantity, 2);
    });

    test('a printed delivery date wins over the order date', () {
      final r = parse('''
Amazon.com
Order placed November 20, 2026
Delivered November 24, 2026
Echo Dot (5th Gen) \$49.99
''');
      expect(r.date, CalendarDate(2026, 11, 24));
    });
  });

  group('Walmart', () {
    test('till slip: UPCs, tax flags and totals', () {
      final r = parse('''
Walmart
Save money. Live better.
( 555 ) 123 - 4567
ST# 01234 OP# 009012 TE# 12 TR# 05678
ONN 32IN ROKU TV 068113109877 F 98.00 N
GV WHOLE MILK 007874235187 F 3.62 N
GV WHOLE MILK 007874235187 F 3.62 N
SUBTOTAL 105.24
TAX 1 7.000 % 6.86
TOTAL 112.10
VISA TEND 112.10
CHANGE DUE 0.00
# ITEMS SOLD 3
11/29/26 14:32:10
''');

      expect(r.store, 'Walmart');
      expect(r.date, CalendarDate(2026, 11, 29));
      expect(r.items, const [
        ParsedReceiptItem(name: 'ONN 32IN ROKU TV', priceCents: 9800),
        ParsedReceiptItem(name: 'GV WHOLE MILK', quantity: 2, priceCents: 362),
      ]);
    });

    test('order email: "Qty" lines and a labelled order number', () {
      final r = parse('''
Walmart.com
Thanks for your order, Alex
Order# 2000123-45678901
Order date: Nov 30, 2026
Ninja Professional Blender BL610
Qty 1
\$89.00
Mainstays 4-Piece Towel Set, Gray
Qty 2
\$17.94
Subtotal \$106.94
''');

      expect(r.store, 'Walmart');
      expect(r.orderNumber, '2000123-45678901');
      expect(r.date, CalendarDate(2026, 11, 30));
      expect(names(r), [
        'Ninja Professional Blender BL610',
        'Mainstays 4-Piece Towel Set, Gray',
      ]);
      expect(r.items[1].quantity, 2);
    });
  });

  test('Target till slip: DPCI first, then the name and its flags', () {
    final r = parse('''
TARGET
Expect More. Pay Less.
212030012 CHAMPION TEE NF \$12.00
057100332 HEARTH HAND MUG T \$9.99
SUBTOTAL \$21.99
T = MN TAX 6.87500% on \$9.99 \$0.69
TOTAL \$22.68
11/27/2026 06:15 PM
''');

    expect(r.store, 'Target');
    expect(r.date, CalendarDate(2026, 11, 27));
    expect(names(r), ['CHAMPION TEE', 'HEARTH HAND MUG']);
    expect(r.preset!.returnWindowDays, 90);
  });

  test('Best Buy receipt: SKU beside the name', () {
    final r = parse('''
BEST BUY #123
Order Number: BBY01-806543210123
Purchase Date: 11/25/2026
Apple - AirPods Pro (2nd generation) SKU: 6447382 \$249.99
Geek Squad Protection \$39.99
Sales Tax \$20.80
''');

    expect(r.store, 'Best Buy');
    expect(r.orderNumber, 'BBY01-806543210123');
    expect(r.date, CalendarDate(2026, 11, 25));
    expect(names(r), [
      'Apple - AirPods Pro (2nd generation)',
      'Geek Squad Protection',
    ]);
  });

  test('Costco till slip: item number before the name', () {
    final r = parse('''
COSTCO WHOLESALE
E 1234567 KS PAPER TOWEL 19.99 A
E 7654321 DYSON V8 VAC 299.99 A
2000123 /1234567 3.00-
SUBTOTAL 316.98
TOTAL 339.17
11/20/2026 10:02
''');

    expect(r.store, 'Costco');
    expect(names(r), ['KS PAPER TOWEL', 'DYSON V8 VAC']);
  });

  group('dates', () {
    test('day-first, ISO and two-digit years all read', () {
      expect(parse('Date: 3 November 2026').date, CalendarDate(2026, 11, 3));
      expect(parse('Order date 2026-10-09').date, CalendarDate(2026, 10, 9));
      expect(parse('Purchased 10/09/26').date, CalendarDate(2026, 10, 9));
      expect(parse('Ordered Sept. 30, 2026').date, CalendarDate(2026, 9, 30));
    });

    test('future and impossible dates are ignored', () {
      expect(parse('Order date: 12/25/2026').date, isNull);
      expect(parse('Order date: 02/30/2026').date, isNull);
      expect(parse('Order date: 13/01/2026').date, isNull);
    });

    test('a promised arrival is not taken as the purchase date', () {
      final r = parse('''
Arriving December 1, 2026
Order placed November 26, 2026
''');
      expect(r.date, CalendarDate(2026, 11, 26));
    });

    test('older than the longest warranty is implausible', () {
      expect(parse('Order date: 01/01/1999').date, isNull);
    });
  });

  group('noise', () {
    test('discounts, payments and totals never become items', () {
      final r = parse('''
Savings \$5.00
Coupon -2.00
Rollback 1.50-
Mastercard \$40.00
Gift Card Balance \$10.00
Delivery fee \$5.99
Total \$40.00
''');
      expect(r.items, isEmpty);
    });

    test('item names that merely contain a summary word survive', () {
      final r = parse('''
SanDisk 128GB microSD Card \$18.99
Prepaid Phone Holder \$7.50
''');
      expect(names(r), ['SanDisk 128GB microSD Card', 'Prepaid Phone Holder']);
    });

    test('text that is not a receipt yields nothing usable', () {
      final r = parse('Dear diary, today I went for a walk.\n\n 42');
      expect(r.items, isEmpty);
      expect(r.store, isNull);
      expect(r.date, isNull);
      expect(r.orderNumber, isNull);
      expect(r.isEmpty, isTrue);
    });

    test('empty input is empty', () {
      expect(parse('').isEmpty, isTrue);
    });

    test('an unknown store still yields its items, with no preset', () {
      final r = parse('''
Corner Hardware
Hammer 16oz \$14.99
Sales Tax \$1.05
''');
      expect(r.store, isNull);
      expect(r.preset, isNull);
      expect(names(r), ['Hammer 16oz']);
    });

    test('a very long name is cut to the item-name limit', () {
      final long = 'Widget ' * 60;
      final r = parse('$long\$5.00');
      expect(r.items.single.name.length, lessThanOrEqualTo(200));
    });

    test('"target" in prose does not make a Target receipt', () {
      expect(parse('Our target is to ship by Friday').store, isNull);
    });

    test('the first retailer named wins over an incidental later one', () {
      final r = parse('''
Walmart.com
Apple AirTag 4 Pack \$79.00
''');
      expect(r.store, 'Walmart');
    });
  });

  group('order pages: sections and printed return dates', () {
    test('pasted without paragraph breaks, delivery chatter is not a name', () {
      // Select-all and copy from an order page: no blank lines, and the
      // delivery note sits directly above the item's first line.
      final r = parse('''
Order placed November 21, 2026 Order # 111-0000001-0000001
Delivered November 24
Package was left in a parcel locker
Rose Gold Watch, Lavender Dial,
24mm Round Case
Sold by: WatchWorldUSA
Return or replace items: Eligible through January 31, 2027
\$39.99
Buy it again
View your item
Delivered November 23
Your package was left near the front door or porch.
Burgundy Dial Watch
Sold by: WatchWorldUSA
\$39.99
''');

      expect(r.items, [
        ParsedReceiptItem(
          name: 'Rose Gold Watch, Lavender Dial, 24mm Round Case',
          priceCents: 3999,
          startDate: CalendarDate(2026, 11, 24),
          returnBy: CalendarDate(2027, 1, 31),
          seller: 'WatchWorldUSA',
        ),
        ParsedReceiptItem(
          name: 'Burgundy Dial Watch',
          priceCents: 3999,
          startDate: CalendarDate(2026, 11, 23),
          seller: 'WatchWorldUSA',
        ),
      ]);
    });

    test('a yearless delivery after New Year belongs to the next year', () {
      final r = parseReceipt(
        '''
Order placed December 28, 2026
Delivered January 3
Desk Lamp
\$24.00
''',
        today: CalendarDate(2027, 1, 10),
      );
      expect(r.items.single.startDate, CalendarDate(2027, 1, 3));
    });

    test('a return date printed under the price is read too', () {
      final r = parse('''
target.com
Order placed November 20, 2026
Delivered on Nov 22, 2026
Threshold Throw Blanket
\$25.00
Return by 02/20/2027
''');
      expect(r.store, 'Target');
      expect(r.items.single.startDate, CalendarDate(2026, 11, 22));
      expect(r.items.single.returnBy, CalendarDate(2027, 2, 20));
    });

    test('a return date beyond the longest window is a misread', () {
      final r = parse('''
Delivered November 24, 2026
Desk Lamp
Return eligible through January 31, 2029
\$24.00
''');
      expect(r.items.single.returnBy, isNull);
    });

    test('refunded and cancelled items are left out', () {
      final r = parse('''
amazon.com
Order placed November 10, 2026
Refund issued
Phone Case
\$12.99
Delivered November 12
Phone Charger
\$19.99
''');
      expect(names(r), ['Phone Charger']);
    });
  });

  group('Amazon order page as a PDF text layer', () {
    // A real order page saved as a PDF, read from its text layer: the
    // summary column's labels wrap ("Estimated tax to be" / "collected:"),
    // and names wrap at hyphens. Names, address, card digits and the order
    // number are placeholders; the layout is as extracted.
    const page = '''
Order Summary
Order placed November 26, 2026 Order # 111-0000000-0000000
Ship to
A. Customer
1 Example St
ANYTOWN, AZ 85000
United States
Payment method
Card •••• 0000
View related transactions
Order Summary
Item(s) Subtotal: \$30.98
Shipping & Handling: \$0.00
Total before tax: \$30.98
Estimated tax to be
collected:
\$2.82
Grand Total: \$33.80
Delivered November 30
Your package was left near the front door or porch.
Heat Shrink Tubing Kit 180PCS 2:1 Ratio - Assorted Sizes
Range: 1/16" to 3/8" Electrical Cable Sleeve Set
Sold by: Example Seller Inc
Return or replace items: Eligible through January 31, 2027
\$13.99
Small Vibration Motors 20PCS Flat Coin Button-
Type Vibrating Motors
Sold by: Example Parts
Return or replace items: Eligible through January 31, 2027
\$16.99
''';

    test('a wrapped summary label is not an item', () {
      final r = parseReceipt(page, today: CalendarDate(2026, 12, 24));
      expect(names(r), isNot(contains('collected')));
      expect(r.items, hasLength(2));
    });

    test('a name wrapped at a hyphen is joined without a space', () {
      final r = parseReceipt(page, today: CalendarDate(2026, 12, 24));
      expect(
        names(r).last,
        'Small Vibration Motors 20PCS Flat Coin Button-Type Vibrating Motors',
      );
    });

    test('each item keeps its delivery date and printed return date', () {
      final r = parseReceipt(page, today: CalendarDate(2026, 12, 24));
      for (final item in r.items) {
        expect(item.startDate, CalendarDate(2026, 11, 30));
        expect(item.returnBy, CalendarDate(2027, 1, 31));
        expect(item.priceCents, isNotNull);
      }
    });

    test('"Sold by … Eligible through … \$price" on one line is not a name',
        () {
      // Some PDF text layers merge a name's detail lines and its price.
      final r = parseReceipt(
        '''
Order placed November 26, 2026 Order # 111-0000000-0000000
Delivered November 30
Heat Shrink Tubing Kit 180PCS Electrical Cable Sleeve Set
Sold by: Example Seller Inc Return or replace items: Eligible through January 31, 2027 \$13.99
''',
        today: CalendarDate(2026, 12, 24),
      );
      expect(r.items, [
        ParsedReceiptItem(
          name: 'Heat Shrink Tubing Kit 180PCS Electrical Cable Sleeve Set',
          priceCents: 1399,
          startDate: CalendarDate(2026, 11, 30),
          returnBy: CalendarDate(2027, 1, 31),
          seller: 'Example Seller Inc',
        ),
      ]);
    });
  });

  group('policies printed on the receipt', () {
    test('a warranty line under an item is its warranty, not its name', () {
      final r = parse('''
Ordered on November 28, 2026
Cordless Drill Kit
1 Year Limited Warranty
Sold by: ToolCo
\$89.00
Phone Case
\$12.00
''');
      expect(names(r), ['Cordless Drill Kit', 'Phone Case']);
      expect(r.items.first.warranty, const PolicyLength(1, DurationUnit.year));
      expect(r.items.last.warranty, isNull);
    });

    test('a warranty stated in a name is read, and the name kept', () {
      final r = parse('''
Robot Vacuum with 2-Year Warranty
\$199.99
''');
      expect(names(r), ['Robot Vacuum with 2-Year Warranty']);
      expect(r.items.single.warranty, const PolicyLength(2, DurationUnit.year));
    });

    test('days, months, words and abbreviations all read', () {
      PolicyLength? w(String line) =>
          parse('Desk Fan\n$line\n\$30.00').items.single.warranty;
      expect(w('Warranty: 90 days'), const PolicyLength(90, DurationUnit.day));
      expect(
          w('18 Month Warranty'), const PolicyLength(18, DurationUnit.month),);
      expect(
        w('Two Year Limited Warranty'),
        const PolicyLength(2, DurationUnit.year),
      );
      expect(
          w('3 YR PROTECTION PLAN'), const PolicyLength(3, DurationUnit.year),);
      expect(w('Lifetime warranty'), isNull, reason: 'no length to track');
      expect(w('Warranty: 25 years'), isNull, reason: 'beyond 20 years');
    });

    test('a warranty for the whole receipt is read from its foot', () {
      final r = parse('''
BEST BUY
12/01/2026
USB-C Cable 6543210 19.99
Laptop Stand 6543211 39.99
SUBTOTAL 59.98
All products include a 90-day manufacturer warranty.
''');
      expect(r.warranty, const PolicyLength(90, DurationUnit.day));
      expect([for (final i in r.items) i.warranty], [null, null]);
    });

    test('a return date for the whole receipt is read', () {
      final r = parse('''
TARGET
12/01/2026
Throw Pillow 012-34-5678 19.99
TOTAL 19.99
Return by 03/01/2027
''');
      expect(r.returnBy, CalendarDate(2027, 3, 1));
      expect(
        r.items.single.returnBy,
        isNull,
        reason: 'it belongs to the receipt, not the last item',
      );
    });

    test('a stated return window reads as days', () {
      for (final (line, days) in [
        ('90 DAY RETURN POLICY', 90),
        ('Returns accepted within 30 days with receipt.', 30),
        ('You have 14 days to return or exchange.', 14),
        ('Return window: 45 days', 45),
      ]) {
        final r = parse('Lamp 24.00\n$line');
        expect(r.returnWindowDays, days, reason: line);
      }
      expect(
        parse('Lamp 24.00\nThank you for shopping').returnWindowDays,
        isNull,
      );
    });

    test('"Sold by" is kept as the seller, unless it is the store itself', () {
      final r = parse('''
amazon.com
Ordered on November 28, 2026
Heat Shrink Tubing Kit
Sold by: Example Seller Inc
\$13.99
Echo Dot
Sold by: Amazon.com Services LLC
\$49.99
''');
      expect([for (final i in r.items) i.seller], ['Example Seller Inc', null]);
    });

    test('a seller on the merged PDF line is kept too', () {
      final r = parseReceipt(
        '''
Order placed November 26, 2026 Order # 111-0000000-0000000
Delivered November 30
Heat Shrink Tubing Kit 180PCS Electrical Cable Sleeve Set
Sold by: Example Seller Inc Return or replace items: Eligible through January 31, 2027 \$13.99
''',
        today: CalendarDate(2026, 12, 24),
      );
      expect(r.items.single.seller, 'Example Seller Inc');
    });
  });

  group('recognising the retailer', () {
    test("two of a retailer's layout phrases identify it without its name", () {
      // An order page screenshot cropped below the logo.
      final r = parse('''
Sold by: Some Seller
Item(s) Subtotal: \$10.00
''');
      expect(r.store, 'Amazon');
    });

    test('one layout phrase alone is a coincidence', () {
      expect(parse('Sold by: Some Seller').store, isNull);
    });

    test("every template offers its store's typical window", () {
      // A template whose store has no preset would be recognised and then
      // fall back to the generic 30 days, silently.
      for (final template in retailerTemplates) {
        expect(
          storePresetFor(template.store),
          isNotNull,
          reason: template.store,
        );
      }
    });
  });
}
