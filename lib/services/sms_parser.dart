import '../models/transaction.dart';

const Map<String, String> defaultAccountMap = {
  '1234': 'Axis Bank',
  '5678': 'ICICI Bank',
  '9012': 'Punjab National Bank',
};

class SmsParser {
  static ParsedTransaction? parse(
    String body,
    String sender, {
    DateTime? date,
    Map<String, String> customAccountMap = defaultAccountMap,
  }) {
    final text = body.toLowerCase();
    final senderLower = sender.toLowerCase();

    // 1. Determine Type: Debit vs Credit
    String? type;
    if (text.contains('debited') ||
        text.contains('spent') ||
        text.contains('paid') ||
        text.contains('withdrawn') ||
        text.contains('transferred') ||
        text.contains('deducted') ||
        text.contains('sent')) {
      type = 'Debit';
    } else if (text.contains('credited') ||
        text.contains('received') ||
        text.contains('deposited') ||
        text.contains('refund') ||
        text.contains('added')) {
      type = 'Credit';
    } else {
      return null; // Not a financial transaction
    }

    // 2. Extract Amount
    double? amount;

    // Pattern A: Currency symbol/code prefix: ₹, Rs., INR, Re.
    final currencyMatch = RegExp(
      r'(?:rs\.?|inr|re\.?|₹)\s*([\d,]+\.?\d*)',
      caseSensitive: false,
    ).firstMatch(body);

    if (currencyMatch != null) {
      amount = double.tryParse(currencyMatch.group(1)!.replaceAll(',', ''));
    }

    // Pattern B: Action prefix: "debited by 1.00", "transferred 500", "debited with Rs 50"
    if (amount == null) {
      final actionMatch = RegExp(
        r'(?:debited|credited|transferred|spent|paid|received)\s+(?:by|for|of|with)?\s*(?:rs\.?|inr\.?|re\.?|₹)?\s*([\d,]+\.?\d*)',
        caseSensitive: false,
      ).firstMatch(body);
      if (actionMatch != null) {
        amount = double.tryParse(actionMatch.group(1)!.replaceAll(',', ''));
      }
    }

    if (amount == null || amount <= 0) return null;

    // 3. Extract Account Number (last 3-6 digits)
    String accountNumber = 'XXXX';
    final acctMatch = RegExp(
      r'(?:a\/?c\.?|acct|acc|account|card|ending(?:\s+with|\s+in)?)(?:\s*(?:no\.?|ending(?:\s+with|\s+in)?|linked)?\s*[:\*\.\#xX\-_]*\s*)(\d{3,6})',
      caseSensitive: false,
    ).firstMatch(body);

    if (acctMatch != null) {
      accountNumber = acctMatch.group(1)!;
    } else {
      // Fallback: search for custom account map keys in the body
      for (final key in customAccountMap.keys) {
        if (key.isNotEmpty && body.contains(key)) {
          accountNumber = key;
          break;
        }
      }
    }

    // 4. Identify Bank Name
    String bankName = 'General Bank';

    if (senderLower.contains('axis') ||
        senderLower.contains('utib') ||
        senderLower.contains('axbk') ||
        text.contains('axis bank') ||
        text.contains('axis')) {
      bankName = 'Axis Bank';
    } else if (senderLower.contains('icici') ||
        text.contains('icici bank') ||
        text.contains('icici')) {
      bankName = 'ICICI Bank';
    } else if (senderLower.contains('hdfc') ||
        text.contains('hdfc bank') ||
        text.contains('hdfc')) {
      bankName = 'HDFC Bank';
    } else if (senderLower.contains('bob') ||
        senderLower.contains('baroda') ||
        text.contains('bank of baroda') ||
        text.contains('baroda') ||
        text.contains('bob a/c') ||
        text.contains('bob acct') ||
        text.contains('bob txn')) {
      bankName = 'Bank of Baroda';
    } else if (senderLower.contains('pnb') ||
        senderLower.contains('punjab') ||
        text.contains('punjab national bank') ||
        text.contains('punjab') ||
        text.contains('pnb')) {
      bankName = 'Punjab National Bank';
    } else if (senderLower.contains('sbi') ||
        senderLower.contains('sbin') ||
        text.contains('state bank') ||
        text.contains('sbi')) {
      bankName = 'State Bank of India';
    } else if (senderLower.contains('kotak') ||
        senderLower.contains('kmbl') ||
        text.contains('kotak bank') ||
        text.contains('kotak')) {
      bankName = 'Kotak Bank';
    } else if (senderLower.contains('canara') ||
        senderLower.contains('cnrb') ||
        text.contains('canara bank') ||
        text.contains('canara')) {
      bankName = 'Canara Bank';
    } else if (senderLower.contains('union') ||
        senderLower.contains('uboi') ||
        text.contains('union bank')) {
      bankName = 'Union Bank of India';
    } else if (senderLower.contains('idfc') ||
        text.contains('idfc bank') ||
        text.contains('idfc first') ||
        text.contains('idfc')) {
      bankName = 'IDFC FIRST Bank';
    } else if (senderLower.contains('indus') ||
        senderLower.contains('indb') ||
        text.contains('indusind')) {
      bankName = 'IndusInd Bank';
    } else if (customAccountMap.containsKey(accountNumber)) {
      bankName = customAccountMap[accountNumber]!;
    } else if (sender.isNotEmpty) {
      bankName = sender.toUpperCase();
    }

    // Formatted account display (e.g., "Axis Bank (..1234)")
    final formattedAccount = '$bankName (..$accountNumber)';

    // 5. Extract Merchant / Payee
    String merchant = 'General';
    final merchantMatch = RegExp(
      r'(?:at|to|info:?|vpa|towards|from)\s+([A-Za-z0-9\s\.\@\-_]+?)(?:\s+thru|\s+through|\s+via|\s+upi|\s+on|\s+ref|\s+avl|\.|\n|$)',
      caseSensitive: false,
    ).firstMatch(body);

    if (merchantMatch != null) {
      merchant = merchantMatch.group(1)!.trim();
      // Clean up common suffix noise
      if (merchant.length > 30) {
        merchant = merchant.substring(0, 30).trim();
      }
    }

    // Filter out customer service / dispute warning messages falsely matched by "to"
    final mLower = merchant.toLowerCase();
    if (mLower.contains('dispute') ||
        mLower.contains('block') ||
        mLower.contains('call 1800') ||
        mLower.contains('not you') ||
        mLower.contains('report') ||
        mLower.startsWith('call ') ||
        mLower.startsWith('sms ')) {
      merchant = 'General';
    }

    // Secondary fallback: check for Info tags (e.g. InfoBIL*INFT*FJC3 or Info CMS*)
    if (merchant == 'General') {
      final infoMatch = RegExp(r'info:?\s*([A-Za-z0-9\*\-_]+)', caseSensitive: false).firstMatch(body);
      if (infoMatch != null) {
        final extractedInfo = infoMatch.group(1)!.trim();
        if (extractedInfo.isNotEmpty && extractedInfo.length <= 30) {
          merchant = extractedInfo;
        }
      }
    }

    // 6. Extract Date & Time if date was not explicitly provided
    DateTime transactionDate = date ?? DateTime.now();
    if (date == null) {
      final parsedDate = _extractDateFromBody(body);
      if (parsedDate != null) {
        transactionDate = parsedDate;
      }
    }

    return ParsedTransaction(
      bankName: bankName,
      account: formattedAccount,
      accountNumber: accountNumber,
      type: type,
      amount: amount,
      merchant: merchant,
      rawBody: body,
      sender: sender,
      timestamp: transactionDate,
    );
  }

  static DateTime? _extractDateFromBody(String body) {
    try {
      // Pattern 1: Dt 08-10-26 08:15:28 or on 08-10-26 08:15:28 or 08/10/2026 08:15:28
      final dtTimeMatch = RegExp(
        r'(?:dt\.?|on|date:?)?\s*(\d{2})[-/](\d{2})[-/](\d{2,4})\s+(\d{2}):(\d{2})(?::(\d{2}))?',
        caseSensitive: false,
      ).firstMatch(body);

      if (dtTimeMatch != null) {
        final d = int.parse(dtTimeMatch.group(1)!);
        final m = int.parse(dtTimeMatch.group(2)!);
        var y = int.parse(dtTimeMatch.group(3)!);
        if (y < 100) y += 2000;
        final hr = int.parse(dtTimeMatch.group(4)!);
        final min = int.parse(dtTimeMatch.group(5)!);
        final sec = dtTimeMatch.group(6) != null ? int.parse(dtTimeMatch.group(6)!) : 0;
        return DateTime(y, m, d, hr, min, sec);
      }

      // Pattern 2: 08-Oct-26 or 08-October-2026
      final monthNameMatch = RegExp(
        r'(\d{1,2})-(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*-(\d{2,4})',
        caseSensitive: false,
      ).firstMatch(body);

      if (monthNameMatch != null) {
        final d = int.parse(monthNameMatch.group(1)!);
        final mStr = monthNameMatch.group(2)!.toLowerCase();
        const months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
        final m = months.indexOf(mStr) + 1;
        var y = int.parse(monthNameMatch.group(3)!);
        if (y < 100) y += 2000;
        return DateTime(y, m, d, 12, 0);
      }

      // Pattern 3: Simple date 08-10-2026 or 08/10/26
      final simpleDateMatch = RegExp(
        r'(?:on|dt:?)?\s*(\d{2})[-/](\d{2})[-/](\d{2,4})',
        caseSensitive: false,
      ).firstMatch(body);

      if (simpleDateMatch != null) {
        final d = int.parse(simpleDateMatch.group(1)!);
        final m = int.parse(simpleDateMatch.group(2)!);
        var y = int.parse(simpleDateMatch.group(3)!);
        if (y < 100) y += 2000;
        return DateTime(y, m, d, 12, 0);
      }
    } catch (_) {
      // Ignore parsing errors and fallback to null
    }
    return null;
  }
}
