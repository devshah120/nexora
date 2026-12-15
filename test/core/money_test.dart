import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/utils/money.dart';

void main() {
  group('Money.format (string-only, Indian grouping)', () {
    test('groups lakhs and crores', () {
      expect(Money.format('1234567.5'), '₹12,34,567.50');
      expect(Money.format('123456789.00'), '₹12,34,56,789.00');
      expect(Money.format('999'), '₹999.00');
      expect(Money.format('1000'), '₹1,000.00');
    });

    test('keeps the exact digits the server sent (no float drift)', () {
      // 0.1 + 0.2 style values must never be re-rounded through double.
      expect(Money.format('0.30'), '₹0.30');
      expect(Money.format('100000000000000.99'), '₹10,00,00,00,00,00,000.99');
    });

    test('negatives and zero', () {
      expect(Money.format('-2500.75'), '−₹2,500.75');
      expect(Money.isZero('0.00'), isTrue);
      expect(Money.isZero('-0'), isTrue);
      expect(Money.isNegative('-0.00'), isFalse);
      expect(Money.isNegative('-1'), isTrue);
    });

    test('non-numeric input is shown as-is', () {
      expect(Money.format('N/A'), 'N/A');
      expect(Money.format(null), '—');
    });

    test('without symbol / decimals (counts)', () {
      expect(Money.format('1500', decimals: 0, showSymbol: false), '1,500');
    });
  });

  group('Money.compact', () {
    test('K / L / Cr', () {
      expect(Money.compact('98200'), '₹98.2K');
      expect(Money.compact('1230000'), '₹12.3L');
      expect(Money.compact('45000000'), '₹4.5Cr');
      expect(Money.compact('500'), '₹500');
      expect(Money.compact('300000'), '₹3L');
    });
  });

  group('Money input', () {
    test('accepts up to 2 decimals, rejects junk', () {
      expect(Money.isValidInput('1500'), isTrue);
      expect(Money.isValidInput('1500.5'), isTrue);
      expect(Money.isValidInput('1500.505'), isFalse);
      expect(Money.isValidInput('abc'), isFalse);
      expect(Money.isValidInput('0'), isFalse);
      expect(Money.isValidInput('0', allowZero: true), isTrue);
      expect(Money.normalizeInput('1,20,000.50'), '120000.50');
    });
  });

  test('formatQty trims trailing zeros', () {
    expect(formatQty(3), '3');
    expect(formatQty(2.5), '2.5');
    expect(formatQty(0.125), '0.125');
  });
}
