import 'models/bill.dart';
import 'saved_list.dart';

/// Keeps every account's bills on this device.
class BillsStore {
  static const _list = SavedList('saved_bills');

  Future<List<Bill>> load() async => [
    for (final item in await _list.load()) Bill.fromJson(item),
  ];

  Future<void> save(List<Bill> bills) =>
      _list.save([for (final bill in bills) bill.toJson()]);
}
