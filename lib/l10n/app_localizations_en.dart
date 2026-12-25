// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get about => 'About';

  @override
  String get accountDeleted =>
      'Deleted on the server. Your groups are still on this device.';

  @override
  String get addExpense => 'Add expense';

  @override
  String get addLaterHint =>
      'You can also add people later or let them join with an invitation.';

  @override
  String get addPerson => 'Add person';

  @override
  String get allSettled => 'Everybody is settled';

  @override
  String get amount => 'Amount';

  @override
  String get appearance => 'Appearance';

  @override
  String get backedUp => 'The group is backed up now.';

  @override
  String get balances => 'Balances';

  @override
  String get bringBack => 'Add to the group again';

  @override
  String get byAmounts => 'by amounts';

  @override
  String get byCategory => 'By category';

  @override
  String get byMonth => 'By month';

  @override
  String get byPercent => 'by percent';

  @override
  String get byPerson => 'By person';

  @override
  String get byShares => 'by shares';

  @override
  String get cameraDenied =>
      'The app may not use the camera. You can allow it in the settings of your phone, or type the code.';

  @override
  String get cameraProblem =>
      'The camera cannot be used right now. You can type the code instead.';

  @override
  String get cancel => 'Cancel';

  @override
  String get catAccommodation => 'Accommodation';

  @override
  String get catDrinks => 'Drinks';

  @override
  String get category => 'Category';

  @override
  String get catEntertainment => 'Entertainment';

  @override
  String get catFood => 'Food';

  @override
  String get catGeneral => 'General';

  @override
  String get catGifts => 'Gifts';

  @override
  String get catGroceries => 'Groceries';

  @override
  String get catHealth => 'Health';

  @override
  String get catShopping => 'Shopping';

  @override
  String get catSports => 'Sports';

  @override
  String get catSubscriptions => 'Subscriptions';

  @override
  String get catTransport => 'Transport';

  @override
  String get catTravel => 'Travel';

  @override
  String get catUtilities => 'Rent and utilities';

  @override
  String get choose => 'Choose';

  @override
  String get close => 'Close';

  @override
  String get closeSearch => 'Close search';

  @override
  String get code => 'Code';

  @override
  String get codeExpired => 'This invitation has expired. Ask for a new one.';

  @override
  String get codeInvalid => 'This code does not exist. Check it for typos.';

  @override
  String get codeRevoked => 'This invitation was withdrawn. Ask for a new one.';

  @override
  String get codeThrottled => 'Too many attempts. Try again in 15 minutes.';

  @override
  String get codeUsedUp =>
      'This invitation was used too often. Ask for a new one.';

  @override
  String conflictChanged(String who, String what) {
    return '$who changed $what at the same time. That version counts now.';
  }

  @override
  String conflictDeleted(String who, String what) {
    return '$who deleted $what while you were changing it.';
  }

  @override
  String get continueAsCopy => 'Continue as my own copy';

  @override
  String converted(String amount, String rate) {
    return 'about $amount, $rate';
  }

  @override
  String get copied => 'Copied';

  @override
  String get copiesBody =>
      'All shared groups go on as copies that only exist on this phone. Changes of the others no longer arrive here.';

  @override
  String get copy => 'Copy';

  @override
  String get copyIban => 'Copy IBAN';

  @override
  String get createFirstGroup => 'Create first group';

  @override
  String get createGroup => 'Create group';

  @override
  String get createInvite => 'Create invitation';

  @override
  String get createRecovery => 'Create recovery code';

  @override
  String get createRecoveryHint => 'Brings your shared groups to a new phone';

  @override
  String get csvHint => 'For spreadsheets, with one column per person';

  @override
  String get currency => 'Currency';

  @override
  String currencyButton(String code) {
    return 'Currency $code, change';
  }

  @override
  String currencyFixed(String code) {
    return '$code, fixed since the first expense';
  }

  @override
  String get date => 'Date';

  @override
  String get decimalKey => 'Decimal point';

  @override
  String get defaultCurrency => 'Currency for new groups';

  @override
  String get delete => 'Delete';

  @override
  String get deleteAccount => 'Delete my data on the server';

  @override
  String get deleteAccountBody =>
      'You leave all shared groups. Groups without anybody else are deleted on the server. In groups with others your entries stay, because their balances depend on them. On this device everything is kept as your own copy.';

  @override
  String get deleteAccountHint => 'Ends your access to all shared groups';

  @override
  String get deleted => 'Deleted';

  @override
  String get deleteDigit => 'Delete last digit';

  @override
  String get deleteForAll => 'Delete group for everybody';

  @override
  String get deleteForAllHint =>
      'The group is deleted on the server and nobody can edit it together any more. Every device keeps its last state.';

  @override
  String get deleteGroup => 'Delete group';

  @override
  String get deleteHint =>
      'The group exists only on this device. It cannot be brought back. Export it first if you still need the numbers.';

  @override
  String get discard => 'Discard';

  @override
  String get discardBody => 'What you entered has not been saved.';

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get done => 'Done';

  @override
  String get edit => 'Edit';

  @override
  String get editExpense => 'Edit expense';

  @override
  String get endAccess => 'End access?';

  @override
  String get endAccessHint =>
      'All devices of this person lose access at once, and open invitations become invalid. The entries stay.';

  @override
  String get endAccessInvited =>
      'Also remove everybody who came through this person’s invitations';

  @override
  String get endAccessOwn =>
      'This is another device of yours. It loses access at once, and open invitations become invalid.';

  @override
  String get enterRate => 'Enter rate';

  @override
  String get entries => 'All entries';

  @override
  String get equalForAll => 'equally for everybody';

  @override
  String equalForSome(int count) {
    return 'equally for $count people';
  }

  @override
  String everyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count months',
      one: 'every month',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count weeks',
      one: 'every week',
    );
    return '$_temp0';
  }

  @override
  String everyYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count years',
      one: 'every year',
    );
    return '$_temp0';
  }

  @override
  String get exchangeRate => 'Exchange rate';

  @override
  String get expense => 'Expense';

  @override
  String get expenseGone =>
      'This expense was deleted. You can find it in the group settings under “Deleted entries”.';

  @override
  String get exportHint => 'All entries as CSV or PDF';

  @override
  String get exportTitle => 'Export';

  @override
  String get fetchRates => 'Get rates';

  @override
  String get formerMember =>
      'No longer in the group, but something is still open';

  @override
  String get formerSettled => 'No longer in the group';

  @override
  String get fromRepetition => 'Created automatically from a repeating expense';

  @override
  String giroHint(String name) {
    return 'Let $name scan this with a banking app. Receiver, amount and purpose are filled in.';
  }

  @override
  String get giroNeedsIban =>
      'The QR code needs your name and IBAN. Both stay on this device.';

  @override
  String get gotMany => 'got money back';

  @override
  String get gotOne => 'got money back';

  @override
  String get gotYou => 'got money back';

  @override
  String get groupCurrencyHint =>
      'All balances are calculated in this currency. Fixed after the first expense.';

  @override
  String get groupFull => 'This group is full.';

  @override
  String get groupGone => 'This group is no longer on this device.';

  @override
  String get groupName => 'Name of the group';

  @override
  String get groupSettings => 'Group settings';

  @override
  String get hasPaidTo => 'paid';

  @override
  String get haveInvite => 'I have an invitation';

  @override
  String get havePaidTo => 'paid';

  @override
  String get history => 'History';

  @override
  String historyCreated(String who, String what) {
    return '$who added $what';
  }

  @override
  String historyDeleted(String who, String what) {
    return '$who deleted $what';
  }

  @override
  String get historyEmpty => 'Nothing yet';

  @override
  String historyRestored(String who, String what) {
    return '$who brought back $what';
  }

  @override
  String historyUpdated(String who, String what) {
    return '$who changed $what';
  }

  @override
  String get ibanHint => 'For the transfer QR code. Stays on this device.';

  @override
  String get ibanInvalid => 'This is not a valid IBAN. Check it for typos.';

  @override
  String get ibanOutside =>
      'The QR code only works with an account in the European Economic Area.';

  @override
  String get importFailed =>
      'The data from the previous app version could not be taken over yet. It is still stored on this device.';

  @override
  String incomplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count expenses have nobody who paid or takes part. They do not count yet.',
      one:
          'One expense has nobody who paid or takes part. It does not count yet.',
    );
    return '$_temp0';
  }

  @override
  String get invite => 'Invite';

  @override
  String invitedBy(String name) {
    return 'invited by $name';
  }

  @override
  String get inviteHint =>
      'Whoever has the invitation can see and edit everything in this group.';

  @override
  String get inviteHintFirst =>
      'So far this group exists only on this device. With the first invitation it is also stored on the server, so that everybody sees the same. Whoever has the invitation can see and edit everything in it.';

  @override
  String inviteMessage(String group, String link, String code) {
    return 'Join “$group” in Split Genesis: $link\n\nOr open the app, tap “Join” and enter this code: $code';
  }

  @override
  String get inviteReady => 'The invitation is ready';

  @override
  String get inviteScanHint =>
      'Let the others scan the code or send it to them.';

  @override
  String inviteTitle(String group) {
    return 'Invite others to “$group”';
  }

  @override
  String inviteValid(String date, int count) {
    return 'Valid until $date for up to $count devices';
  }

  @override
  String get isShared => 'Stored on the server and up to date on all devices';

  @override
  String get join => 'Join';

  @override
  String get joinHint =>
      'Scan the QR code of the invitation or enter the code.';

  @override
  String get joinPrivacyHint =>
      'After joining you see everything in this group, and everybody in it sees what you enter there.';

  @override
  String joinQuestion(String group) {
    return 'Join “$group”?';
  }

  @override
  String get joinTitle => 'Join a group';

  @override
  String get keepDeleted => 'Leave it deleted';

  @override
  String get keepTheirs => 'Leave as it is';

  @override
  String get kind => 'Kind';

  @override
  String get kindCouple => 'Couple';

  @override
  String get kindEvent => 'Event';

  @override
  String get kindHousehold => 'Household';

  @override
  String get kindOfGroup => 'Symbol';

  @override
  String get kindOther => 'Other';

  @override
  String get kindTrip => 'Trip';

  @override
  String lastSynced(String time) {
    return 'Last updated $time';
  }

  @override
  String get leave => 'Leave';

  @override
  String get leaveGroup => 'Leave group';

  @override
  String get leaveHint =>
      'The group disappears from this device. Your entries stay for the others.';

  @override
  String get leaveOpenBalance => 'You are not settled yet.';

  @override
  String leaveUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count of your changes have not reached the others. They are lost when you leave.',
      one:
          'One of your changes has not reached the others. It is lost when you leave.',
    );
    return '$_temp0';
  }

  @override
  String lessFor(String name) {
    return 'Less for $name';
  }

  @override
  String get licenses => 'Licenses';

  @override
  String linePaid(String amount) {
    return 'paid $amount';
  }

  @override
  String lineShare(String amount) {
    return 'share $amount';
  }

  @override
  String get loadError => 'This could not be loaded.';

  @override
  String get loading => 'Loading …';

  @override
  String get markPaid => 'Mark as paid';

  @override
  String memberGets(String name, String amount) {
    return '$name gets $amount';
  }

  @override
  String memberOwes(String name, String amount) {
    return '$name still pays $amount';
  }

  @override
  String memberSettled(String name) {
    return '$name is settled';
  }

  @override
  String memberUnsure(String name) {
    return '$name: not everything counts yet';
  }

  @override
  String get membersTitle => 'People';

  @override
  String get meObject => 'me';

  @override
  String get missing => 'Missing';

  @override
  String missingRates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries have no exchange rate and do not count yet.',
      one: 'One entry has no exchange rate and does not count yet.',
    );
    return '$_temp0';
  }

  @override
  String get modeAmounts => 'Amounts';

  @override
  String get modeEqual => 'Equally';

  @override
  String get modePercent => 'Percent';

  @override
  String get modeShares => 'Shares';

  @override
  String moreFor(String name) {
    return 'More for $name';
  }

  @override
  String get name => 'Name';

  @override
  String nameAndYou(String name) {
    return '$name (you)';
  }

  @override
  String get nameHint => 'Suggested as your name in new groups';

  @override
  String get nameNeeded => 'Enter a name.';

  @override
  String get nameTaken => 'Somebody in the group already has this name.';

  @override
  String get needsYou => 'Please look at this';

  @override
  String get newDevice => 'New phone';

  @override
  String get newExpense => 'New expense';

  @override
  String get newGroup => 'New group';

  @override
  String get next => 'Next';

  @override
  String get noAccess => 'You no longer have access to this group.';

  @override
  String get nobodyPaid => 'Nobody paid';

  @override
  String get nobodyTakesPart => 'At least one person has to take part.';

  @override
  String get noConnection => 'No connection to the server. Try again later.';

  @override
  String get noEntriesYet => 'There are no entries yet.';

  @override
  String get noExpenses => 'Nothing entered yet. Start with the first expense.';

  @override
  String get noGroups => 'No groups yet';

  @override
  String get noGroupsHint =>
      'Create a group for a trip or your home, or join one with an invitation.';

  @override
  String get noLongerShared =>
      'You no longer have access to this group. The last state stays readable here.';

  @override
  String get notAnInvite => 'This is not an invitation to Split Genesis.';

  @override
  String get notANumber => 'Not a number';

  @override
  String get notChosenYet => 'Has not chosen a name yet';

  @override
  String get note => 'Note';

  @override
  String get noteGet => 'you get';

  @override
  String get noteOwe => 'you still pay';

  @override
  String get noteSettled => 'settled';

  @override
  String get nothingFound => 'Nothing found';

  @override
  String get notInTheList => 'I am not in the list';

  @override
  String get notSaved =>
      'This could not be saved. Check the free space of the phone and try again.';

  @override
  String get notSentYet => 'Not transferred yet';

  @override
  String get offlineNever => 'Not connected. This group has never been synced.';

  @override
  String offlineSince(String time) {
    return 'Not connected. State of $time';
  }

  @override
  String get onlyBackUp => 'Only back up, without inviting anybody';

  @override
  String onlyFor(String name) {
    return 'only for $name';
  }

  @override
  String get onlyMine => 'Only mine';

  @override
  String get onlyOnePaid => 'Only one person paid';

  @override
  String get onlyOnThisDevice => 'Only on this device';

  @override
  String get onlyOnThisDeviceHint =>
      'Nothing of it is on a server. Tap to share it or back it up.';

  @override
  String get openInvites => 'Open invitations';

  @override
  String get otherDetails => 'other details';

  @override
  String get otherPayment => 'Enter another payment';

  @override
  String get otherPeople => 'other people take part';

  @override
  String get otherSplit => 'split differently';

  @override
  String get owner => 'manages the group';

  @override
  String get ownShare => 'own share';

  @override
  String paidBy(String names) {
    return 'paid by $names';
  }

  @override
  String get paidMany => 'paid';

  @override
  String get paidOne => 'paid';

  @override
  String get paidYou => 'paid';

  @override
  String get partOfIt => 'Other amount';

  @override
  String get paused => 'Paused';

  @override
  String get payment => 'Payment';

  @override
  String paymentOf(String amount) {
    return 'the payment of $amount';
  }

  @override
  String get paymentSaved => 'Payment entered';

  @override
  String paymentTitle(String from, String to) {
    return '$from to $to';
  }

  @override
  String pays(String from, String to, String amount) {
    return '$from pays $to $amount';
  }

  @override
  String paysYou(String from, String amount) {
    return '$from pays you $amount';
  }

  @override
  String get pdfHint => 'To read and print, with balances';

  @override
  String people(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String personNumber(int number) {
    return 'Person $number';
  }

  @override
  String get pleaseCheck => 'Please check';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyDelete =>
      'When you leave a group, this device loses access to it. When the last person leaves, the group is deleted on the server. In the settings you can delete all your data on the server.';

  @override
  String get privacyDeleteTitle => 'Deleting';

  @override
  String get privacyLead => 'No account, no ads, no tracking';

  @override
  String get privacyLocal =>
      'A group is stored only on this device at first. Nothing of it is transferred until you invite somebody or switch on the backup.';

  @override
  String get privacyLocalTitle => 'On your device';

  @override
  String get privacyNone =>
      'Your IBAN stays on this device. The camera is only used to scan invitations. The app does not read contacts, does not know your location and contains no analytics.';

  @override
  String get privacyNoneTitle => 'What the app does not do';

  @override
  String get privacyRates =>
      'For expenses in another currency the app asks frankfurter.dev for the rates of that day. Only the date is sent, and your IP address as with every connection. No amounts, no names.';

  @override
  String get privacyRatesTitle => 'Exchange rates';

  @override
  String get privacyShared =>
      'In a shared group the name of the group, the names of the people, expenses, payments and notes are stored on the server. Everybody with access to the group can read them, and so can the operator of the server. Instead of an account there is a random identifier without name or email address. When signing in, the server stores your IP address and the identifier of the app.';

  @override
  String get privacySharedTitle => 'In shared groups';

  @override
  String get qrCode => 'QR code of the invitation';

  @override
  String quoted(String text) {
    return '“$text”';
  }

  @override
  String rateFrom(String date) {
    return 'rate of $date';
  }

  @override
  String get rateHint => 'For example the rate from your card statement';

  @override
  String get rateInvalid => 'Enter a number above zero.';

  @override
  String get rateManual => 'own rate';

  @override
  String get rateMissing => 'Rate is missing';

  @override
  String get rateMissingLong =>
      'The exchange rate is missing. Until then this does not count.';

  @override
  String get rateNotFound =>
      'No exchange rate found. You can enter it yourself or save without it and add it later.';

  @override
  String get rateTooLarge =>
      'With this rate the amount becomes impossibly large. Check the rate.';

  @override
  String recovered(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groups are back',
      one: 'One group is back',
      zero: 'No further groups found',
    );
    return '$_temp0';
  }

  @override
  String get recoveryCode => 'Recovery code';

  @override
  String get recoveryKeep =>
      'Keep it like a password: whoever has it can open your shared groups. It works until you create a new one. Groups that are only on this device are not included.';

  @override
  String get recoveryNothing =>
      'So far all groups are only on this device. Back one up first: open the group, then “Invite”.';

  @override
  String get refund => 'Money back';

  @override
  String refused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes were not accepted by the server. Open them and save them again.',
      one:
          'One change was not accepted by the server. Open it and save it again.',
    );
    return '$_temp0';
  }

  @override
  String get refusedThis =>
      'The server did not accept this version. The others do not see it yet. Edit it and save it again.';

  @override
  String get remind => 'Send reminder';

  @override
  String reminder(String from, String amount, String to, String group) {
    return 'Hi $from, $amount for “$group” is still open, to be paid to $to.';
  }

  @override
  String get remove => 'Remove';

  @override
  String removed(String name) {
    return '$name was removed';
  }

  @override
  String removedStillAccess(String name) {
    return '$name was removed. Whoever manages the group can end the access under “Invite”.';
  }

  @override
  String get removeFromGroup => 'Remove from the group';

  @override
  String get removeHint => 'Entries and balance stay';

  @override
  String get rename => 'Change name';

  @override
  String get repeat => 'Repeat';

  @override
  String get repeatHint =>
      'The expense is entered again on every due date. You can pause it in the group settings.';

  @override
  String get repeatNever => 'Does not repeat';

  @override
  String get repetitions => 'Repeating expenses';

  @override
  String get restore => 'Bring back';

  @override
  String get restored => 'Brought back';

  @override
  String reviewImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count expenses from the previous app version did not add up. Please check them.',
      one:
          'One expense from the previous app version did not add up. Please check it.',
    );
    return '$_temp0';
  }

  @override
  String get reviewThis =>
      'In the previous app version the parts of this expense did not add up to the amount. Check the split and save.';

  @override
  String get revoke => 'Withdraw';

  @override
  String get sameNameTwice => 'several people use this name';

  @override
  String get save => 'Save';

  @override
  String saveAmount(String amount) {
    return 'Save $amount';
  }

  @override
  String scaleRow(String text) {
    return '$text. Shows why.';
  }

  @override
  String get scan => 'Scan QR code';

  @override
  String get scanHint => 'Point the camera at the QR code of the invitation.';

  @override
  String get search => 'Search';

  @override
  String get searchCurrency => 'Search currency';

  @override
  String get searchHint => 'Title, person, amount';

  @override
  String get sendInvite => 'Send invitation';

  @override
  String get settings => 'Settings';

  @override
  String get settleUp => 'Settle up';

  @override
  String get severalPaid => 'Several people paid';

  @override
  String get sharedElsewhere =>
      'This group was already shared from another device, and this one has no access to it. Ask for an invitation, or continue with your own copy.';

  @override
  String get sharingUnavailable => 'Sharing is not set up in this version';

  @override
  String get sharingUnavailableHint =>
      'Everything else works. The group stays on this device.';

  @override
  String get show => 'Show';

  @override
  String get showGiroCode => 'QR code for the transfer';

  @override
  String get signedOut =>
      'This phone has lost its access to your shared groups. Nothing on it is gone. Enter your recovery code. Without one, go on with your own copies, and then let somebody invite you again.';

  @override
  String get signedOutShort =>
      'This phone has lost its access. Enter your recovery code first.';

  @override
  String since(String date) {
    return 'since $date';
  }

  @override
  String get somebody => 'Somebody';

  @override
  String spentTogether(String amount) {
    return '$amount spent together';
  }

  @override
  String splitHow(String text) {
    return 'Split $text';
  }

  @override
  String get splitTitle => 'Who takes part?';

  @override
  String get statistics => 'Statistics';

  @override
  String stillMissing(String amount) {
    return '$amount still missing';
  }

  @override
  String get stopRepetition => 'Delete repetition?';

  @override
  String get stopRepetitionHint => 'Expenses that were already entered stay.';

  @override
  String get storage => 'Storage';

  @override
  String get sumPaid => 'Paid';

  @override
  String get sumPayments => 'Payments';

  @override
  String get sumShare => 'Own share';

  @override
  String get syncing => 'Updating …';

  @override
  String get theGroup => 'the group';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeSystem => 'Automatic';

  @override
  String get theRepetition => 'a repeating expense';

  @override
  String get theRest => 'The rest';

  @override
  String get thisDevice => 'this device';

  @override
  String get titleField => 'Title';

  @override
  String get today => 'Today';

  @override
  String tooMuch(String amount) {
    return '$amount too much';
  }

  @override
  String get total => 'Total';

  @override
  String totalGet(String amount) {
    return 'You get $amount in total';
  }

  @override
  String totalOwe(String amount) {
    return 'You still pay $amount in total';
  }

  @override
  String get transfersHint =>
      'This way it takes the fewest payments. Nobody’s balance changes because of it.';

  @override
  String transfersNeeded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments settle everything',
      one: 'One payment settles everything',
    );
    return '$_temp0';
  }

  @override
  String get trash => 'Deleted entries';

  @override
  String get trashEmpty => 'Nothing was deleted';

  @override
  String get tryAgain => 'Try again';

  @override
  String get undo => 'Undo';

  @override
  String unreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries come from a newer app version and are not shown here. Update the app.',
      one:
          'One entry comes from a newer app version and is not shown here. Update the app.',
    );
    return '$_temp0';
  }

  @override
  String get usedOnOtherDevice => 'Already used on another device';

  @override
  String usedTimes(int uses, int max) {
    return 'Used $uses of $max times';
  }

  @override
  String get useMine => 'Use my version';

  @override
  String get useRecovery => 'Use recovery code';

  @override
  String get useRecoveryHint => 'Brings back the groups from your old phone';

  @override
  String validUntil(String date) {
    return 'Valid until $date';
  }

  @override
  String valueFor(String name) {
    return 'Value for $name';
  }

  @override
  String waiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes are being transferred',
      one: '1 change is being transferred',
    );
    return '$_temp0';
  }

  @override
  String waitingOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes are waiting for a connection',
      one: '1 change is waiting for a connection',
    );
    return '$_temp0';
  }

  @override
  String get wasKept => 'not removed';

  @override
  String get wasRemoved => 'removed';

  @override
  String get welcomeExact =>
      'Every cent adds up, and you can see why somebody owes what.';

  @override
  String get welcomeNoAccount => 'No account, no daily limit, no ads.';

  @override
  String get welcomeOffline =>
      'Works without a network. Shared groups are updated later.';

  @override
  String get welcomeTitle => 'Share costs without doing the maths';

  @override
  String get whatFor => 'What for? (optional)';

  @override
  String get whoAreYou => 'Who are you?';

  @override
  String get whoAreYouHint =>
      'Choose your name, so the app can show what you get or still pay.';

  @override
  String get whoGot => 'Who got the money?';

  @override
  String get whoHasAccess => 'Who has access';

  @override
  String get whoIsIn => 'Who is in?';

  @override
  String get whoPaid => 'Who paid?';

  @override
  String get whyHint =>
      'This is how the balance comes about. Tap a line for details.';

  @override
  String get withoutYou => 'without you';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get you => 'You';

  @override
  String get youElsewhere => 'Your other device';

  @override
  String youGet(String amount) {
    return 'You get $amount';
  }

  @override
  String get youObject => 'you';

  @override
  String youOwe(String amount) {
    return 'You still pay $amount';
  }

  @override
  String youPay(String name, String amount) {
    return 'You pay $name $amount';
  }

  @override
  String get yourIban => 'Your IBAN';

  @override
  String get yourName => 'Your name';

  @override
  String yourShare(String amount) {
    return 'Your share $amount';
  }

  @override
  String yourVersion(String text) {
    return 'Your version: $text';
  }

  @override
  String get youSettled => 'You are settled';

  @override
  String get youUnsure => 'Not everything counts yet';
}
