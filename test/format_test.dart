import 'package:bespoke_customer/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('indian digit grouping', () {
    expect(groupIndian(0), '0');
    expect(groupIndian(999), '999');
    expect(groupIndian(1000), '1,000');
    expect(groupIndian(123456), '1,23,456');
    expect(groupIndian(1234567), '12,34,567');
    expect(groupIndian(120000000), '12,00,00,000');
    expect(groupIndian(-45000), '-45,000');
  });

  test('money rounds to whole rupees', () {
    expect(formatMoney(null), '₹0');
    expect(formatMoney(1234567.49), '₹12,34,567');
    expect(formatMoney(99.5), '₹100');
  });

  test('dates and times', () {
    final d = DateTime(2026, 3, 12, 9, 41);
    expect(formatDate(d), '12 Mar 2026');
    expect(formatTime(d), '9:41 AM');
    expect(formatTime(DateTime(2026, 3, 12, 0, 5)), '12:05 AM');
    expect(formatTime(DateTime(2026, 3, 12, 12, 0)), '12:00 PM');
    expect(formatTime(DateTime(2026, 3, 12, 18, 7)), '6:07 PM');
    expect(formatDate(null), '');
  });

  test('initials', () {
    expect(InitialsAvatar.initialsOf('Ananya Sharma'), 'AS');
    expect(InitialsAvatar.initialsOf('  ravi  kumar  nair '), 'RN');
    expect(InitialsAvatar.initialsOf('Meera'), 'M');
    expect(InitialsAvatar.initialsOf(''), '·');
  });
}
