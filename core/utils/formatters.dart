import 'package:intl/intl.dart';

abstract final class AppFormatters {
  static final NumberFormat _pkrFormat = NumberFormat.currency(
    locale: 'en_PK',
    symbol: 'PKR ',
    decimalDigits: 0,
  );

  static String pkr(num amount) => _pkrFormat.format(amount);

  static String shortDate(DateTime date) =>
      DateFormat('EEE, d MMM').format(date);

  static String time(DateTime date) => DateFormat('h:mm a').format(date);

  static String duration(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
  }
}
