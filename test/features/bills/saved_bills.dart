import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';

/// The bills as they are on the device now.
Future<List<Bill>> savedBills() => BillsStore().load();

/// The raw text on the device, for checking that damaged data is left alone.
Future<String?> rawSavedBills() async =>
    (await SharedPreferences.getInstance()).getString('saved_bills');
