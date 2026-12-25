import 'package:chronosky/features/purchases/receipts/ocr_layout.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

/// Amazon "Order Summary" pages, end to end from OCR to items.
///
/// These are real pages — saved by a phone's scanner as image-only PDFs, so
/// the app has to OCR them — read by an on-device recogniser that, like ML
/// Kit, returns one fragment per printed line with its bounding box
/// (left, top, right, bottom). OCR errors are kept as read ("IOEP51447KO",
/// "50/0" for "5%", "I" for "|"); the names, addresses, card digits and order
/// numbers are replaced with placeholders.
///
/// What makes the layout hard: three columns side by side at the top, item
/// names wrapped over up to three lines, items grouped under "Delivered
/// November 24" headings with no year, items not yet delivered, and a printed
/// last day to return per item.
void main() {
  final today = CalendarDate(2026, 11, 29);

  ParsedReceipt read(String tsv) => parseReceipt(
        rowsFromFragments([
          for (final row in tsv.trim().split('\n'))
            if (row.split('\t')
                case [final l, final t, final r, final b, final text])
              OcrFragment(
                text: text,
                left: double.parse(l),
                top: double.parse(t),
                right: double.parse(r),
                bottom: double.parse(b),
              ),
        ]).join('\n'),
        today: today,
      );

  test('two watches, delivered on different days, each with its return date',
      () {
    final r = read(_twoWatches);

    expect(r.store, 'Amazon');
    expect(r.orderNumber, '111-0000001-0000001');
    expect(r.date, CalendarDate(2026, 11, 21), reason: 'order placed');
    expect(r.items, [
      ParsedReceiptItem(
        name: "Jessica Simpson Women's Watch, Wrist Watch for Women I Rose "
            'Gold, Lavender Dial, 24mm Round Case, Crystal Bezel',
        priceCents: 3999,
        startDate: CalendarDate(2026, 11, 24),
        returnBy: CalendarDate(2027, 1, 31),
        seller: 'WatchWorldUSA',
      ),
      ParsedReceiptItem(
        name: "ELLEN TRACY Women's Watch, Wrist Watch for Women I Rose "
            'Goldtone, Burgundy Dial, 22mm Cushion Case, Crystal Accents, '
            'Bracelet Band',
        priceCents: 3999,
        startDate: CalendarDate(2026, 11, 23),
        returnBy: CalendarDate(2027, 1, 31),
        seller: 'WatchWorldUSA',
      ),
    ]);
  });

  test('five parts: three still arriving, two delivered', () {
    final r = read(_fiveParts);

    expect(r.store, 'Amazon');
    expect(r.orderNumber, '111-0000002-0000002');
    expect(r.date, CalendarDate(2026, 11, 26));
    expect(r.items, [
      const ParsedReceiptItem(
        name: 'E-Projects IOEP51447KO 47k Ohm Resistors, 1/4 W, 50/0 '
            '(Pack of 10)',
        priceCents: 653,
        awaitingDelivery: true,
        seller: 'E-Projects, LLC',
      ),
      const ParsedReceiptItem(
        name: 'IOPairs JST-PH 2.0 2 Pin Male and Female Connector Soft '
            'Silicone Cable 10cm for Battery JJRC H36 H67 Blade Inductrix '
            'EOIO',
        priceCents: 769,
        awaitingDelivery: true,
        seller: 'Zhansheng Electronics',
      ),
      const ParsedReceiptItem(
        name: 'Electriduct 180PCS Heat Shrink Tubing Kit 2:1 Ratio - 4" '
            'Length Assorted Sizes Range: 1/16" to 3/8" (5 Colors: Black, '
            'Blue, Red, White, Yellow) Electrical Cable Sleeve Insulation Set',
        priceCents: 999,
        awaitingDelivery: true,
        seller: 'Electriduct lnc',
      ),
      ParsedReceiptItem(
        name: 'CBAZY Hook up Wire Kit (Stranded Wire Kit) 30 Gauge Flexible '
            'Silicone Rubber Electric Wire 6 Colors 32.8 feet Each 30 AWG',
        priceCents: 1399,
        startDate: CalendarDate(2026, 11, 28),
        returnBy: CalendarDate(2027, 1, 31),
        seller: 'CBAZY',
      ),
      ParsedReceiptItem(
        name: 'Small Vibration Motors 20PCS 10x3mm DC 3V Micro Mini Tiny Flat '
            'Coin Button-Type Vibrating Motors for Mobile Cell Phone Pager '
            'Tablet Household Appliances',
        priceCents: 1699,
        startDate: CalendarDate(2026, 11, 28),
        returnBy: CalendarDate(2027, 1, 31),
        seller: 'TwinPro',
      ),
    ]);
  });

  test('the summary column is not mistaken for items', () {
    final names = [for (final i in read(_twoWatches).items) i.name];
    for (final noise in ['Subtotal', 'Shipping', 'Total', 'Gift Card', 'Sam']) {
      expect(names.where((n) => n.contains(noise)), isEmpty, reason: noise);
    }
  });
}

/// left, top, right, bottom, text — one OCR line per row.
const String _twoWatches = r'''
26	32	314	68	Order Summary
25	127	410	150	Order placed November 21, 2026
54	200	138	225	Ship to
55	240	216	258	Sam Rivera
55	273	299	290	100 MAIN ST
55	305	353	326	SPRINGFIELD, CA 90000-0000
55	336	209	354	United States
55	597	370	618	Delivered November 24
55	636	449	660	Package was left in a parcel locker
462	127	830	145	Order # 111-0000001-0000001
474	200	677	225	Payment method
573	241	784	263	Amazon Gift Card
573	282	806	306	$77.55 balance applied
575	335	700	355	Prime Visa
758	335	820	355	0000
574	376	1003	395	Earns 5% back on all items See terms and
573	408	682	427	conditions
496	471	764	489	View related transactions
1013	200	1206	225	Order Summary
1014	245	1204	268	Item(s) Subtotal:
1013	278	1140	301	Shipping &
1014	310	1123	333	Handling:
1012	341	1201	360	Total before tax:
1014	374	1237	392	Estimated tax to be
1013	406	1122	424	collected:
1013	437	1222	456	Gift Card Amount:
1013	468	1160	488	Grand Total:
1348	243	1427	267	$79.98
1363	275	1427	299	$0.00
1348	339	1427	363	$79.98
1363	371	1427	395	$5.80
1338	435	1426	459	-$77.55
1362	466	1427	491	$8.23
226	708	1034	732	Jessica Simpson Women's Watch, Wrist Watch for Women I Rose Gold,
227	741	776	764	Lavender Dial, 24mm Round Case, Crystal Bezel
226	775	480	797	Sold by: WatchWorldUSA
227	807	816	829	Return or replace items: Eligible through January 31, 2027
226	837	290	858	$39.99
55	913	369	934	Delivered November 23
53	953	645	977	Your package was left near the front door or porch.
227	1025	939	1049	ELLEN TRACY Women's Watch, Wrist Watch for Women I Rose
227	1058	953	1081	Goldtone, Burgundy Dial, 22mm Cushion Case, Crystal Accents,
227	1090	384	1108	Bracelet Band
226	1124	480	1146	Sold by: WatchWorldUSA
227	1156	816	1178	Return or replace items: Eligible through January 31, 2027
226	1185	290	1206	$39.99
''';

const String _fiveParts = r'''
26	33	314	69	Order Summary
25	129	410	152	Order placed November 26, 2026
54	202	138	227	Ship to
53	243	162	266	Alex Doe
53	276	335	293	200 OAK AVE
54	308	357	329	SPRINGFIELD, AZ 85000-0000
54	339	209	357	United States
55	535	370	562	Now arriving tomorrow
462	129	830	147	Order # 111-0000002-0000002
474	202	677	227	Payment method
575	244	957	265	Bank Cash Rewards
574	285	626	305	0000
497	353	765	371	View related transactions
1014	202	1206	227	Order Summary
1014	248	1204	271	Item(s) Subtotal:
1014	281	1140	304	Shipping &
1014	313	1123	336	Handling:
1012	344	1201	363	Total before tax:
1014	377	1237	395	Estimated tax to be
1013	409	1122	427	collected:
1014	439	1160	459	Grand Total:
1349	246	1427	270	$55.19
1364	278	1428	302	$0.00
1349	342	1427	366	$55.19
1364	374	1427	398	$5.02
1347	437	1424	462	$60.21
54	577	748	601	Previously expected November 29. We're sorry for the delay.
227	649	1018	673	E-Projects IOEP51447KO 47k Ohm Resistors, 1/4 W, 50/0 (Pack of 10)
226	682	462	704	Sold by: E-Projects, LLC
226	713	278	734	$6.53
227	828	991	847	IOPairs JST-PH 2.0 2 Pin Male and Female Connector Soft Silicone
226	860	911	884	Cable 10cm for Battery JJRC H36 H67 Blade Inductrix EOIO
226	893	539	915	Sold by: Zhansheng Electronics
226	924	278	945	$7.69
227	1008	960	1031	Electriduct 180PCS Heat Shrink Tubing Kit 2:1 Ratio - 4" Length
225	1039	1032	1063	Assorted Sizes Range: 1/16" to 3/8" (5 Colors: Black, Blue, Red, White,
225	1071	742	1094	Yellow) Electrical Cable Sleeve Insulation Set
226	1104	456	1126	Sold by: Electriduct lnc
226	1135	278	1156	$9.99
55	1209	370	1230	Delivered November 28
53	1252	645	1276	Your package was left near the front door or porch.
226	1324	947	1348	CBAZY Hook up Wire Kit (Stranded Wire Kit) 30 Gauge Flexible
226	1356	929	1375	Silicone Rubber Electric Wire 6 Colors 32.8 feet Each 30 AWG
226	1388	380	1410	Sold by: CBAZY
227	1420	816	1442	Return or replace items: Eligible through January 31, 2027
226	1451	290	1472	$13.99
226	1504	996	1527	Small Vibration Motors 20PCS 10x3mm DC 3V Micro Mini Tiny Flat
226	1535	1040	1559	Coin Button-Type Vibrating Motors for Mobile Cell Phone Pager Tablet
227	1568	481	1591	Household Appliances
226	1599	394	1621	Sold by: TwinPro
227	1631	816	1653	Return or replace items: Eligible through January 31, 2027
226	1662	290	1683	$16.99
''';
