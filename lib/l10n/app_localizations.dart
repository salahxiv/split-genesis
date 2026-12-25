import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted on the server. Your groups are still on this device.'**
  String get accountDeleted;

  /// No description provided for @addExpense.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get addExpense;

  /// No description provided for @addLaterHint.
  ///
  /// In en, this message translates to:
  /// **'You can also add people later or let them join with an invitation.'**
  String get addLaterHint;

  /// No description provided for @addPerson.
  ///
  /// In en, this message translates to:
  /// **'Add person'**
  String get addPerson;

  /// No description provided for @allSettled.
  ///
  /// In en, this message translates to:
  /// **'Everybody is settled'**
  String get allSettled;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @backedUp.
  ///
  /// In en, this message translates to:
  /// **'The group is backed up now.'**
  String get backedUp;

  /// No description provided for @balances.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get balances;

  /// No description provided for @bringBack.
  ///
  /// In en, this message translates to:
  /// **'Add to the group again'**
  String get bringBack;

  /// No description provided for @byAmounts.
  ///
  /// In en, this message translates to:
  /// **'by amounts'**
  String get byAmounts;

  /// No description provided for @byCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get byCategory;

  /// No description provided for @byMonth.
  ///
  /// In en, this message translates to:
  /// **'By month'**
  String get byMonth;

  /// No description provided for @byPercent.
  ///
  /// In en, this message translates to:
  /// **'by percent'**
  String get byPercent;

  /// No description provided for @byPerson.
  ///
  /// In en, this message translates to:
  /// **'By person'**
  String get byPerson;

  /// No description provided for @byShares.
  ///
  /// In en, this message translates to:
  /// **'by shares'**
  String get byShares;

  /// No description provided for @cameraDenied.
  ///
  /// In en, this message translates to:
  /// **'The app may not use the camera. You can allow it in the settings of your phone, or type the code.'**
  String get cameraDenied;

  /// No description provided for @cameraProblem.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot be used right now. You can type the code instead.'**
  String get cameraProblem;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @catAccommodation.
  ///
  /// In en, this message translates to:
  /// **'Accommodation'**
  String get catAccommodation;

  /// No description provided for @catDrinks.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get catDrinks;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @catEntertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get catEntertainment;

  /// No description provided for @catFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get catFood;

  /// No description provided for @catGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get catGeneral;

  /// No description provided for @catGifts.
  ///
  /// In en, this message translates to:
  /// **'Gifts'**
  String get catGifts;

  /// No description provided for @catGroceries.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get catGroceries;

  /// No description provided for @catHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get catHealth;

  /// No description provided for @catShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get catShopping;

  /// No description provided for @catSports.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get catSports;

  /// No description provided for @catSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get catSubscriptions;

  /// No description provided for @catTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get catTransport;

  /// No description provided for @catTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get catTravel;

  /// No description provided for @catUtilities.
  ///
  /// In en, this message translates to:
  /// **'Rent and utilities'**
  String get catUtilities;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @closeSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @codeExpired.
  ///
  /// In en, this message translates to:
  /// **'This invitation has expired. Ask for a new one.'**
  String get codeExpired;

  /// No description provided for @codeInvalid.
  ///
  /// In en, this message translates to:
  /// **'This code does not exist. Check it for typos.'**
  String get codeInvalid;

  /// No description provided for @codeRevoked.
  ///
  /// In en, this message translates to:
  /// **'This invitation was withdrawn. Ask for a new one.'**
  String get codeRevoked;

  /// No description provided for @codeThrottled.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in 15 minutes.'**
  String get codeThrottled;

  /// No description provided for @codeUsedUp.
  ///
  /// In en, this message translates to:
  /// **'This invitation was used too often. Ask for a new one.'**
  String get codeUsedUp;

  /// No description provided for @conflictChanged.
  ///
  /// In en, this message translates to:
  /// **'{who} changed {what} at the same time. That version counts now.'**
  String conflictChanged(String who, String what);

  /// No description provided for @conflictDeleted.
  ///
  /// In en, this message translates to:
  /// **'{who} deleted {what} while you were changing it.'**
  String conflictDeleted(String who, String what);

  /// No description provided for @continueAsCopy.
  ///
  /// In en, this message translates to:
  /// **'Continue as my own copy'**
  String get continueAsCopy;

  /// No description provided for @converted.
  ///
  /// In en, this message translates to:
  /// **'about {amount}, {rate}'**
  String converted(String amount, String rate);

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @copiesBody.
  ///
  /// In en, this message translates to:
  /// **'All shared groups go on as copies that only exist on this phone. Changes of the others no longer arrive here.'**
  String get copiesBody;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copyIban.
  ///
  /// In en, this message translates to:
  /// **'Copy IBAN'**
  String get copyIban;

  /// No description provided for @createFirstGroup.
  ///
  /// In en, this message translates to:
  /// **'Create first group'**
  String get createFirstGroup;

  /// No description provided for @createGroup.
  ///
  /// In en, this message translates to:
  /// **'Create group'**
  String get createGroup;

  /// No description provided for @createInvite.
  ///
  /// In en, this message translates to:
  /// **'Create invitation'**
  String get createInvite;

  /// No description provided for @createRecovery.
  ///
  /// In en, this message translates to:
  /// **'Create recovery code'**
  String get createRecovery;

  /// No description provided for @createRecoveryHint.
  ///
  /// In en, this message translates to:
  /// **'Brings your shared groups to a new phone'**
  String get createRecoveryHint;

  /// No description provided for @csvHint.
  ///
  /// In en, this message translates to:
  /// **'For spreadsheets, with one column per person'**
  String get csvHint;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @currencyButton.
  ///
  /// In en, this message translates to:
  /// **'Currency {code}, change'**
  String currencyButton(String code);

  /// No description provided for @currencyFixed.
  ///
  /// In en, this message translates to:
  /// **'{code}, fixed since the first expense'**
  String currencyFixed(String code);

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @decimalKey.
  ///
  /// In en, this message translates to:
  /// **'Decimal point'**
  String get decimalKey;

  /// No description provided for @defaultCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency for new groups'**
  String get defaultCurrency;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete my data on the server'**
  String get deleteAccount;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'You leave all shared groups. Groups without anybody else are deleted on the server. In groups with others your entries stay, because their balances depend on them. On this device everything is kept as your own copy.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Ends your access to all shared groups'**
  String get deleteAccountHint;

  /// No description provided for @deleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deleted;

  /// No description provided for @deleteDigit.
  ///
  /// In en, this message translates to:
  /// **'Delete last digit'**
  String get deleteDigit;

  /// No description provided for @deleteForAll.
  ///
  /// In en, this message translates to:
  /// **'Delete group for everybody'**
  String get deleteForAll;

  /// No description provided for @deleteForAllHint.
  ///
  /// In en, this message translates to:
  /// **'The group is deleted on the server and nobody can edit it together any more. Every device keeps its last state.'**
  String get deleteForAllHint;

  /// No description provided for @deleteGroup.
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get deleteGroup;

  /// No description provided for @deleteHint.
  ///
  /// In en, this message translates to:
  /// **'The group exists only on this device. It cannot be brought back. Export it first if you still need the numbers.'**
  String get deleteHint;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @discardBody.
  ///
  /// In en, this message translates to:
  /// **'What you entered has not been saved.'**
  String get discardBody;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardTitle;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @editExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit expense'**
  String get editExpense;

  /// No description provided for @endAccess.
  ///
  /// In en, this message translates to:
  /// **'End access?'**
  String get endAccess;

  /// No description provided for @endAccessHint.
  ///
  /// In en, this message translates to:
  /// **'All devices of this person lose access at once, and open invitations become invalid. The entries stay.'**
  String get endAccessHint;

  /// No description provided for @endAccessInvited.
  ///
  /// In en, this message translates to:
  /// **'Also remove everybody who came through this person’s invitations'**
  String get endAccessInvited;

  /// No description provided for @endAccessOwn.
  ///
  /// In en, this message translates to:
  /// **'This is another device of yours. It loses access at once, and open invitations become invalid.'**
  String get endAccessOwn;

  /// No description provided for @enterRate.
  ///
  /// In en, this message translates to:
  /// **'Enter rate'**
  String get enterRate;

  /// No description provided for @entries.
  ///
  /// In en, this message translates to:
  /// **'All entries'**
  String get entries;

  /// No description provided for @equalForAll.
  ///
  /// In en, this message translates to:
  /// **'equally for everybody'**
  String get equalForAll;

  /// No description provided for @equalForSome.
  ///
  /// In en, this message translates to:
  /// **'equally for {count} people'**
  String equalForSome(int count);

  /// No description provided for @everyMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every month} other{every {count} months}}'**
  String everyMonths(int count);

  /// No description provided for @everyWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every week} other{every {count} weeks}}'**
  String everyWeeks(int count);

  /// No description provided for @everyYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every year} other{every {count} years}}'**
  String everyYears(int count);

  /// No description provided for @exchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Exchange rate'**
  String get exchangeRate;

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @expenseGone.
  ///
  /// In en, this message translates to:
  /// **'This expense was deleted. You can find it in the group settings under “Deleted entries”.'**
  String get expenseGone;

  /// No description provided for @exportHint.
  ///
  /// In en, this message translates to:
  /// **'All entries as CSV or PDF'**
  String get exportHint;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportTitle;

  /// No description provided for @fetchRates.
  ///
  /// In en, this message translates to:
  /// **'Get rates'**
  String get fetchRates;

  /// No description provided for @formerMember.
  ///
  /// In en, this message translates to:
  /// **'No longer in the group, but something is still open'**
  String get formerMember;

  /// No description provided for @formerSettled.
  ///
  /// In en, this message translates to:
  /// **'No longer in the group'**
  String get formerSettled;

  /// No description provided for @fromRepetition.
  ///
  /// In en, this message translates to:
  /// **'Created automatically from a repeating expense'**
  String get fromRepetition;

  /// No description provided for @giroHint.
  ///
  /// In en, this message translates to:
  /// **'Let {name} scan this with a banking app. Receiver, amount and purpose are filled in.'**
  String giroHint(String name);

  /// No description provided for @giroNeedsIban.
  ///
  /// In en, this message translates to:
  /// **'The QR code needs your name and IBAN. Both stay on this device.'**
  String get giroNeedsIban;

  /// No description provided for @gotMany.
  ///
  /// In en, this message translates to:
  /// **'got money back'**
  String get gotMany;

  /// No description provided for @gotOne.
  ///
  /// In en, this message translates to:
  /// **'got money back'**
  String get gotOne;

  /// No description provided for @gotYou.
  ///
  /// In en, this message translates to:
  /// **'got money back'**
  String get gotYou;

  /// No description provided for @groupCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'All balances are calculated in this currency. Fixed after the first expense.'**
  String get groupCurrencyHint;

  /// No description provided for @groupFull.
  ///
  /// In en, this message translates to:
  /// **'This group is full.'**
  String get groupFull;

  /// No description provided for @groupGone.
  ///
  /// In en, this message translates to:
  /// **'This group is no longer on this device.'**
  String get groupGone;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Name of the group'**
  String get groupName;

  /// No description provided for @groupSettings.
  ///
  /// In en, this message translates to:
  /// **'Group settings'**
  String get groupSettings;

  /// No description provided for @hasPaidTo.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get hasPaidTo;

  /// No description provided for @haveInvite.
  ///
  /// In en, this message translates to:
  /// **'I have an invitation'**
  String get haveInvite;

  /// No description provided for @havePaidTo.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get havePaidTo;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @historyCreated.
  ///
  /// In en, this message translates to:
  /// **'{who} added {what}'**
  String historyCreated(String who, String what);

  /// No description provided for @historyDeleted.
  ///
  /// In en, this message translates to:
  /// **'{who} deleted {what}'**
  String historyDeleted(String who, String what);

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet'**
  String get historyEmpty;

  /// No description provided for @historyRestored.
  ///
  /// In en, this message translates to:
  /// **'{who} brought back {what}'**
  String historyRestored(String who, String what);

  /// No description provided for @historyUpdated.
  ///
  /// In en, this message translates to:
  /// **'{who} changed {what}'**
  String historyUpdated(String who, String what);

  /// No description provided for @ibanHint.
  ///
  /// In en, this message translates to:
  /// **'For the transfer QR code. Stays on this device.'**
  String get ibanHint;

  /// No description provided for @ibanInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a valid IBAN. Check it for typos.'**
  String get ibanInvalid;

  /// No description provided for @ibanOutside.
  ///
  /// In en, this message translates to:
  /// **'The QR code only works with an account in the European Economic Area.'**
  String get ibanOutside;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'The data from the previous app version could not be taken over yet. It is still stored on this device.'**
  String get importFailed;

  /// No description provided for @incomplete.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One expense has nobody who paid or takes part. It does not count yet.} other{{count} expenses have nobody who paid or takes part. They do not count yet.}}'**
  String incomplete(int count);

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @invitedBy.
  ///
  /// In en, this message translates to:
  /// **'invited by {name}'**
  String invitedBy(String name);

  /// No description provided for @inviteHint.
  ///
  /// In en, this message translates to:
  /// **'Whoever has the invitation can see and edit everything in this group.'**
  String get inviteHint;

  /// No description provided for @inviteHintFirst.
  ///
  /// In en, this message translates to:
  /// **'So far this group exists only on this device. With the first invitation it is also stored on the server, so that everybody sees the same. Whoever has the invitation can see and edit everything in it.'**
  String get inviteHintFirst;

  /// No description provided for @inviteMessage.
  ///
  /// In en, this message translates to:
  /// **'Join “{group}” in Split Genesis: {link}\n\nOr open the app, tap “Join” and enter this code: {code}'**
  String inviteMessage(String group, String link, String code);

  /// No description provided for @inviteReady.
  ///
  /// In en, this message translates to:
  /// **'The invitation is ready'**
  String get inviteReady;

  /// No description provided for @inviteScanHint.
  ///
  /// In en, this message translates to:
  /// **'Let the others scan the code or send it to them.'**
  String get inviteScanHint;

  /// No description provided for @inviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite others to “{group}”'**
  String inviteTitle(String group);

  /// No description provided for @inviteValid.
  ///
  /// In en, this message translates to:
  /// **'Valid until {date} for up to {count} devices'**
  String inviteValid(String date, int count);

  /// No description provided for @isShared.
  ///
  /// In en, this message translates to:
  /// **'Stored on the server and up to date on all devices'**
  String get isShared;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @joinHint.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code of the invitation or enter the code.'**
  String get joinHint;

  /// No description provided for @joinPrivacyHint.
  ///
  /// In en, this message translates to:
  /// **'After joining you see everything in this group, and everybody in it sees what you enter there.'**
  String get joinPrivacyHint;

  /// No description provided for @joinQuestion.
  ///
  /// In en, this message translates to:
  /// **'Join “{group}”?'**
  String joinQuestion(String group);

  /// No description provided for @joinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join a group'**
  String get joinTitle;

  /// No description provided for @keepDeleted.
  ///
  /// In en, this message translates to:
  /// **'Leave it deleted'**
  String get keepDeleted;

  /// No description provided for @keepTheirs.
  ///
  /// In en, this message translates to:
  /// **'Leave as it is'**
  String get keepTheirs;

  /// No description provided for @kind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get kind;

  /// No description provided for @kindCouple.
  ///
  /// In en, this message translates to:
  /// **'Couple'**
  String get kindCouple;

  /// No description provided for @kindEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get kindEvent;

  /// No description provided for @kindHousehold.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get kindHousehold;

  /// No description provided for @kindOfGroup.
  ///
  /// In en, this message translates to:
  /// **'Symbol'**
  String get kindOfGroup;

  /// No description provided for @kindOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get kindOther;

  /// No description provided for @kindTrip.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get kindTrip;

  /// No description provided for @lastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last updated {time}'**
  String lastSynced(String time);

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @leaveGroup.
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get leaveGroup;

  /// No description provided for @leaveHint.
  ///
  /// In en, this message translates to:
  /// **'The group disappears from this device. Your entries stay for the others.'**
  String get leaveHint;

  /// No description provided for @leaveOpenBalance.
  ///
  /// In en, this message translates to:
  /// **'You are not settled yet.'**
  String get leaveOpenBalance;

  /// No description provided for @leaveUnsent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One of your changes has not reached the others. It is lost when you leave.} other{{count} of your changes have not reached the others. They are lost when you leave.}}'**
  String leaveUnsent(int count);

  /// No description provided for @lessFor.
  ///
  /// In en, this message translates to:
  /// **'Less for {name}'**
  String lessFor(String name);

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get licenses;

  /// No description provided for @linePaid.
  ///
  /// In en, this message translates to:
  /// **'paid {amount}'**
  String linePaid(String amount);

  /// No description provided for @lineShare.
  ///
  /// In en, this message translates to:
  /// **'share {amount}'**
  String lineShare(String amount);

  /// No description provided for @loadError.
  ///
  /// In en, this message translates to:
  /// **'This could not be loaded.'**
  String get loadError;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading …'**
  String get loading;

  /// No description provided for @markPaid.
  ///
  /// In en, this message translates to:
  /// **'Mark as paid'**
  String get markPaid;

  /// No description provided for @memberGets.
  ///
  /// In en, this message translates to:
  /// **'{name} gets {amount}'**
  String memberGets(String name, String amount);

  /// No description provided for @memberOwes.
  ///
  /// In en, this message translates to:
  /// **'{name} still pays {amount}'**
  String memberOwes(String name, String amount);

  /// No description provided for @memberSettled.
  ///
  /// In en, this message translates to:
  /// **'{name} is settled'**
  String memberSettled(String name);

  /// No description provided for @memberUnsure.
  ///
  /// In en, this message translates to:
  /// **'{name}: not everything counts yet'**
  String memberUnsure(String name);

  /// No description provided for @membersTitle.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get membersTitle;

  /// No description provided for @meObject.
  ///
  /// In en, this message translates to:
  /// **'me'**
  String get meObject;

  /// No description provided for @missing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get missing;

  /// No description provided for @missingRates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One entry has no exchange rate and does not count yet.} other{{count} entries have no exchange rate and do not count yet.}}'**
  String missingRates(int count);

  /// No description provided for @modeAmounts.
  ///
  /// In en, this message translates to:
  /// **'Amounts'**
  String get modeAmounts;

  /// No description provided for @modeEqual.
  ///
  /// In en, this message translates to:
  /// **'Equally'**
  String get modeEqual;

  /// No description provided for @modePercent.
  ///
  /// In en, this message translates to:
  /// **'Percent'**
  String get modePercent;

  /// No description provided for @modeShares.
  ///
  /// In en, this message translates to:
  /// **'Shares'**
  String get modeShares;

  /// No description provided for @moreFor.
  ///
  /// In en, this message translates to:
  /// **'More for {name}'**
  String moreFor(String name);

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @nameAndYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String nameAndYou(String name);

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Suggested as your name in new groups'**
  String get nameHint;

  /// No description provided for @nameNeeded.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get nameNeeded;

  /// No description provided for @nameTaken.
  ///
  /// In en, this message translates to:
  /// **'Somebody in the group already has this name.'**
  String get nameTaken;

  /// No description provided for @needsYou.
  ///
  /// In en, this message translates to:
  /// **'Please look at this'**
  String get needsYou;

  /// No description provided for @newDevice.
  ///
  /// In en, this message translates to:
  /// **'New phone'**
  String get newDevice;

  /// No description provided for @newExpense.
  ///
  /// In en, this message translates to:
  /// **'New expense'**
  String get newExpense;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get newGroup;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @noAccess.
  ///
  /// In en, this message translates to:
  /// **'You no longer have access to this group.'**
  String get noAccess;

  /// No description provided for @nobodyPaid.
  ///
  /// In en, this message translates to:
  /// **'Nobody paid'**
  String get nobodyPaid;

  /// No description provided for @nobodyTakesPart.
  ///
  /// In en, this message translates to:
  /// **'At least one person has to take part.'**
  String get nobodyTakesPart;

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. Try again later.'**
  String get noConnection;

  /// No description provided for @noEntriesYet.
  ///
  /// In en, this message translates to:
  /// **'There are no entries yet.'**
  String get noEntriesYet;

  /// No description provided for @noExpenses.
  ///
  /// In en, this message translates to:
  /// **'Nothing entered yet. Start with the first expense.'**
  String get noExpenses;

  /// No description provided for @noGroups.
  ///
  /// In en, this message translates to:
  /// **'No groups yet'**
  String get noGroups;

  /// No description provided for @noGroupsHint.
  ///
  /// In en, this message translates to:
  /// **'Create a group for a trip or your home, or join one with an invitation.'**
  String get noGroupsHint;

  /// No description provided for @noLongerShared.
  ///
  /// In en, this message translates to:
  /// **'You no longer have access to this group. The last state stays readable here.'**
  String get noLongerShared;

  /// No description provided for @notAnInvite.
  ///
  /// In en, this message translates to:
  /// **'This is not an invitation to Split Genesis.'**
  String get notAnInvite;

  /// No description provided for @notANumber.
  ///
  /// In en, this message translates to:
  /// **'Not a number'**
  String get notANumber;

  /// No description provided for @notChosenYet.
  ///
  /// In en, this message translates to:
  /// **'Has not chosen a name yet'**
  String get notChosenYet;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @noteGet.
  ///
  /// In en, this message translates to:
  /// **'you get'**
  String get noteGet;

  /// No description provided for @noteOwe.
  ///
  /// In en, this message translates to:
  /// **'you still pay'**
  String get noteOwe;

  /// No description provided for @noteSettled.
  ///
  /// In en, this message translates to:
  /// **'settled'**
  String get noteSettled;

  /// No description provided for @nothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get nothingFound;

  /// No description provided for @notInTheList.
  ///
  /// In en, this message translates to:
  /// **'I am not in the list'**
  String get notInTheList;

  /// No description provided for @notSaved.
  ///
  /// In en, this message translates to:
  /// **'This could not be saved. Check the free space of the phone and try again.'**
  String get notSaved;

  /// No description provided for @notSentYet.
  ///
  /// In en, this message translates to:
  /// **'Not transferred yet'**
  String get notSentYet;

  /// No description provided for @offlineNever.
  ///
  /// In en, this message translates to:
  /// **'Not connected. This group has never been synced.'**
  String get offlineNever;

  /// No description provided for @offlineSince.
  ///
  /// In en, this message translates to:
  /// **'Not connected. State of {time}'**
  String offlineSince(String time);

  /// No description provided for @onlyBackUp.
  ///
  /// In en, this message translates to:
  /// **'Only back up, without inviting anybody'**
  String get onlyBackUp;

  /// No description provided for @onlyFor.
  ///
  /// In en, this message translates to:
  /// **'only for {name}'**
  String onlyFor(String name);

  /// No description provided for @onlyMine.
  ///
  /// In en, this message translates to:
  /// **'Only mine'**
  String get onlyMine;

  /// No description provided for @onlyOnePaid.
  ///
  /// In en, this message translates to:
  /// **'Only one person paid'**
  String get onlyOnePaid;

  /// No description provided for @onlyOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Only on this device'**
  String get onlyOnThisDevice;

  /// No description provided for @onlyOnThisDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Nothing of it is on a server. Tap to share it or back it up.'**
  String get onlyOnThisDeviceHint;

  /// No description provided for @openInvites.
  ///
  /// In en, this message translates to:
  /// **'Open invitations'**
  String get openInvites;

  /// No description provided for @otherDetails.
  ///
  /// In en, this message translates to:
  /// **'other details'**
  String get otherDetails;

  /// No description provided for @otherPayment.
  ///
  /// In en, this message translates to:
  /// **'Enter another payment'**
  String get otherPayment;

  /// No description provided for @otherPeople.
  ///
  /// In en, this message translates to:
  /// **'other people take part'**
  String get otherPeople;

  /// No description provided for @otherSplit.
  ///
  /// In en, this message translates to:
  /// **'split differently'**
  String get otherSplit;

  /// No description provided for @owner.
  ///
  /// In en, this message translates to:
  /// **'manages the group'**
  String get owner;

  /// No description provided for @ownShare.
  ///
  /// In en, this message translates to:
  /// **'own share'**
  String get ownShare;

  /// No description provided for @paidBy.
  ///
  /// In en, this message translates to:
  /// **'paid by {names}'**
  String paidBy(String names);

  /// No description provided for @paidMany.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get paidMany;

  /// No description provided for @paidOne.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get paidOne;

  /// No description provided for @paidYou.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get paidYou;

  /// No description provided for @partOfIt.
  ///
  /// In en, this message translates to:
  /// **'Other amount'**
  String get partOfIt;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payment;

  /// No description provided for @paymentOf.
  ///
  /// In en, this message translates to:
  /// **'the payment of {amount}'**
  String paymentOf(String amount);

  /// No description provided for @paymentSaved.
  ///
  /// In en, this message translates to:
  /// **'Payment entered'**
  String get paymentSaved;

  /// No description provided for @paymentTitle.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String paymentTitle(String from, String to);

  /// No description provided for @pays.
  ///
  /// In en, this message translates to:
  /// **'{from} pays {to} {amount}'**
  String pays(String from, String to, String amount);

  /// No description provided for @paysYou.
  ///
  /// In en, this message translates to:
  /// **'{from} pays you {amount}'**
  String paysYou(String from, String amount);

  /// No description provided for @pdfHint.
  ///
  /// In en, this message translates to:
  /// **'To read and print, with balances'**
  String get pdfHint;

  /// No description provided for @people.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String people(int count);

  /// No description provided for @personNumber.
  ///
  /// In en, this message translates to:
  /// **'Person {number}'**
  String personNumber(int number);

  /// No description provided for @pleaseCheck.
  ///
  /// In en, this message translates to:
  /// **'Please check'**
  String get pleaseCheck;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacyDelete.
  ///
  /// In en, this message translates to:
  /// **'When you leave a group, this device loses access to it. When the last person leaves, the group is deleted on the server. In the settings you can delete all your data on the server.'**
  String get privacyDelete;

  /// No description provided for @privacyDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Deleting'**
  String get privacyDeleteTitle;

  /// No description provided for @privacyLead.
  ///
  /// In en, this message translates to:
  /// **'No account, no ads, no tracking'**
  String get privacyLead;

  /// No description provided for @privacyLocal.
  ///
  /// In en, this message translates to:
  /// **'A group is stored only on this device at first. Nothing of it is transferred until you invite somebody or switch on the backup.'**
  String get privacyLocal;

  /// No description provided for @privacyLocalTitle.
  ///
  /// In en, this message translates to:
  /// **'On your device'**
  String get privacyLocalTitle;

  /// No description provided for @privacyNone.
  ///
  /// In en, this message translates to:
  /// **'Your IBAN stays on this device. The camera is only used to scan invitations. The app does not read contacts, does not know your location and contains no analytics.'**
  String get privacyNone;

  /// No description provided for @privacyNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'What the app does not do'**
  String get privacyNoneTitle;

  /// No description provided for @privacyRates.
  ///
  /// In en, this message translates to:
  /// **'For expenses in another currency the app asks frankfurter.dev for the rates of that day. Only the date is sent, and your IP address as with every connection. No amounts, no names.'**
  String get privacyRates;

  /// No description provided for @privacyRatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Exchange rates'**
  String get privacyRatesTitle;

  /// No description provided for @privacyShared.
  ///
  /// In en, this message translates to:
  /// **'In a shared group the name of the group, the names of the people, expenses, payments and notes are stored on the server. Everybody with access to the group can read them, and so can the operator of the server. Instead of an account there is a random identifier without name or email address. When signing in, the server stores your IP address and the identifier of the app.'**
  String get privacyShared;

  /// No description provided for @privacySharedTitle.
  ///
  /// In en, this message translates to:
  /// **'In shared groups'**
  String get privacySharedTitle;

  /// No description provided for @qrCode.
  ///
  /// In en, this message translates to:
  /// **'QR code of the invitation'**
  String get qrCode;

  /// No description provided for @quoted.
  ///
  /// In en, this message translates to:
  /// **'“{text}”'**
  String quoted(String text);

  /// No description provided for @rateFrom.
  ///
  /// In en, this message translates to:
  /// **'rate of {date}'**
  String rateFrom(String date);

  /// No description provided for @rateHint.
  ///
  /// In en, this message translates to:
  /// **'For example the rate from your card statement'**
  String get rateHint;

  /// No description provided for @rateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number above zero.'**
  String get rateInvalid;

  /// No description provided for @rateManual.
  ///
  /// In en, this message translates to:
  /// **'own rate'**
  String get rateManual;

  /// No description provided for @rateMissing.
  ///
  /// In en, this message translates to:
  /// **'Rate is missing'**
  String get rateMissing;

  /// No description provided for @rateMissingLong.
  ///
  /// In en, this message translates to:
  /// **'The exchange rate is missing. Until then this does not count.'**
  String get rateMissingLong;

  /// No description provided for @rateNotFound.
  ///
  /// In en, this message translates to:
  /// **'No exchange rate found. You can enter it yourself or save without it and add it later.'**
  String get rateNotFound;

  /// No description provided for @rateTooLarge.
  ///
  /// In en, this message translates to:
  /// **'With this rate the amount becomes impossibly large. Check the rate.'**
  String get rateTooLarge;

  /// No description provided for @recovered.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No further groups found} =1{One group is back} other{{count} groups are back}}'**
  String recovered(int count);

  /// No description provided for @recoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get recoveryCode;

  /// No description provided for @recoveryKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep it like a password: whoever has it can open your shared groups. It works until you create a new one. Groups that are only on this device are not included.'**
  String get recoveryKeep;

  /// No description provided for @recoveryNothing.
  ///
  /// In en, this message translates to:
  /// **'So far all groups are only on this device. Back one up first: open the group, then “Invite”.'**
  String get recoveryNothing;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Money back'**
  String get refund;

  /// No description provided for @refused.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One change was not accepted by the server. Open it and save it again.} other{{count} changes were not accepted by the server. Open them and save them again.}}'**
  String refused(int count);

  /// No description provided for @refusedThis.
  ///
  /// In en, this message translates to:
  /// **'The server did not accept this version. The others do not see it yet. Edit it and save it again.'**
  String get refusedThis;

  /// No description provided for @remind.
  ///
  /// In en, this message translates to:
  /// **'Send reminder'**
  String get remind;

  /// No description provided for @reminder.
  ///
  /// In en, this message translates to:
  /// **'Hi {from}, {amount} for “{group}” is still open, to be paid to {to}.'**
  String reminder(String from, String amount, String to, String group);

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @removed.
  ///
  /// In en, this message translates to:
  /// **'{name} was removed'**
  String removed(String name);

  /// No description provided for @removedStillAccess.
  ///
  /// In en, this message translates to:
  /// **'{name} was removed. Whoever manages the group can end the access under “Invite”.'**
  String removedStillAccess(String name);

  /// No description provided for @removeFromGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove from the group'**
  String get removeFromGroup;

  /// No description provided for @removeHint.
  ///
  /// In en, this message translates to:
  /// **'Entries and balance stay'**
  String get removeHint;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Change name'**
  String get rename;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @repeatHint.
  ///
  /// In en, this message translates to:
  /// **'The expense is entered again on every due date. You can pause it in the group settings.'**
  String get repeatHint;

  /// No description provided for @repeatNever.
  ///
  /// In en, this message translates to:
  /// **'Does not repeat'**
  String get repeatNever;

  /// No description provided for @repetitions.
  ///
  /// In en, this message translates to:
  /// **'Repeating expenses'**
  String get repetitions;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Bring back'**
  String get restore;

  /// No description provided for @restored.
  ///
  /// In en, this message translates to:
  /// **'Brought back'**
  String get restored;

  /// No description provided for @reviewImported.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One expense from the previous app version did not add up. Please check it.} other{{count} expenses from the previous app version did not add up. Please check them.}}'**
  String reviewImported(int count);

  /// No description provided for @reviewThis.
  ///
  /// In en, this message translates to:
  /// **'In the previous app version the parts of this expense did not add up to the amount. Check the split and save.'**
  String get reviewThis;

  /// No description provided for @revoke.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get revoke;

  /// No description provided for @sameNameTwice.
  ///
  /// In en, this message translates to:
  /// **'several people use this name'**
  String get sameNameTwice;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveAmount.
  ///
  /// In en, this message translates to:
  /// **'Save {amount}'**
  String saveAmount(String amount);

  /// No description provided for @scaleRow.
  ///
  /// In en, this message translates to:
  /// **'{text}. Shows why.'**
  String scaleRow(String text);

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get scan;

  /// No description provided for @scanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the QR code of the invitation.'**
  String get scanHint;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchCurrency.
  ///
  /// In en, this message translates to:
  /// **'Search currency'**
  String get searchCurrency;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Title, person, amount'**
  String get searchHint;

  /// No description provided for @sendInvite.
  ///
  /// In en, this message translates to:
  /// **'Send invitation'**
  String get sendInvite;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @settleUp.
  ///
  /// In en, this message translates to:
  /// **'Settle up'**
  String get settleUp;

  /// No description provided for @severalPaid.
  ///
  /// In en, this message translates to:
  /// **'Several people paid'**
  String get severalPaid;

  /// No description provided for @sharedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'This group was already shared from another device, and this one has no access to it. Ask for an invitation, or continue with your own copy.'**
  String get sharedElsewhere;

  /// No description provided for @sharingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sharing is not set up in this version'**
  String get sharingUnavailable;

  /// No description provided for @sharingUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'Everything else works. The group stays on this device.'**
  String get sharingUnavailableHint;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @showGiroCode.
  ///
  /// In en, this message translates to:
  /// **'QR code for the transfer'**
  String get showGiroCode;

  /// No description provided for @signedOut.
  ///
  /// In en, this message translates to:
  /// **'This phone has lost its access to your shared groups. Nothing on it is gone. Enter your recovery code. Without one, go on with your own copies, and then let somebody invite you again.'**
  String get signedOut;

  /// No description provided for @signedOutShort.
  ///
  /// In en, this message translates to:
  /// **'This phone has lost its access. Enter your recovery code first.'**
  String get signedOutShort;

  /// No description provided for @since.
  ///
  /// In en, this message translates to:
  /// **'since {date}'**
  String since(String date);

  /// No description provided for @somebody.
  ///
  /// In en, this message translates to:
  /// **'Somebody'**
  String get somebody;

  /// No description provided for @spentTogether.
  ///
  /// In en, this message translates to:
  /// **'{amount} spent together'**
  String spentTogether(String amount);

  /// No description provided for @splitHow.
  ///
  /// In en, this message translates to:
  /// **'Split {text}'**
  String splitHow(String text);

  /// No description provided for @splitTitle.
  ///
  /// In en, this message translates to:
  /// **'Who takes part?'**
  String get splitTitle;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @stillMissing.
  ///
  /// In en, this message translates to:
  /// **'{amount} still missing'**
  String stillMissing(String amount);

  /// No description provided for @stopRepetition.
  ///
  /// In en, this message translates to:
  /// **'Delete repetition?'**
  String get stopRepetition;

  /// No description provided for @stopRepetitionHint.
  ///
  /// In en, this message translates to:
  /// **'Expenses that were already entered stay.'**
  String get stopRepetitionHint;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @sumPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get sumPaid;

  /// No description provided for @sumPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get sumPayments;

  /// No description provided for @sumShare.
  ///
  /// In en, this message translates to:
  /// **'Own share'**
  String get sumShare;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Updating …'**
  String get syncing;

  /// No description provided for @theGroup.
  ///
  /// In en, this message translates to:
  /// **'the group'**
  String get theGroup;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get themeSystem;

  /// No description provided for @theRepetition.
  ///
  /// In en, this message translates to:
  /// **'a repeating expense'**
  String get theRepetition;

  /// No description provided for @theRest.
  ///
  /// In en, this message translates to:
  /// **'The rest'**
  String get theRest;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'this device'**
  String get thisDevice;

  /// No description provided for @titleField.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get titleField;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tooMuch.
  ///
  /// In en, this message translates to:
  /// **'{amount} too much'**
  String tooMuch(String amount);

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @totalGet.
  ///
  /// In en, this message translates to:
  /// **'You get {amount} in total'**
  String totalGet(String amount);

  /// No description provided for @totalOwe.
  ///
  /// In en, this message translates to:
  /// **'You still pay {amount} in total'**
  String totalOwe(String amount);

  /// No description provided for @transfersHint.
  ///
  /// In en, this message translates to:
  /// **'This way it takes the fewest payments. Nobody’s balance changes because of it.'**
  String get transfersHint;

  /// No description provided for @transfersNeeded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One payment settles everything} other{{count} payments settle everything}}'**
  String transfersNeeded(int count);

  /// No description provided for @trash.
  ///
  /// In en, this message translates to:
  /// **'Deleted entries'**
  String get trash;

  /// No description provided for @trashEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing was deleted'**
  String get trashEmpty;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @unreadable.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One entry comes from a newer app version and is not shown here. Update the app.} other{{count} entries come from a newer app version and are not shown here. Update the app.}}'**
  String unreadable(int count);

  /// No description provided for @usedOnOtherDevice.
  ///
  /// In en, this message translates to:
  /// **'Already used on another device'**
  String get usedOnOtherDevice;

  /// No description provided for @usedTimes.
  ///
  /// In en, this message translates to:
  /// **'Used {uses} of {max} times'**
  String usedTimes(int uses, int max);

  /// No description provided for @useMine.
  ///
  /// In en, this message translates to:
  /// **'Use my version'**
  String get useMine;

  /// No description provided for @useRecovery.
  ///
  /// In en, this message translates to:
  /// **'Use recovery code'**
  String get useRecovery;

  /// No description provided for @useRecoveryHint.
  ///
  /// In en, this message translates to:
  /// **'Brings back the groups from your old phone'**
  String get useRecoveryHint;

  /// No description provided for @validUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until {date}'**
  String validUntil(String date);

  /// No description provided for @valueFor.
  ///
  /// In en, this message translates to:
  /// **'Value for {name}'**
  String valueFor(String name);

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change is being transferred} other{{count} changes are being transferred}}'**
  String waiting(int count);

  /// No description provided for @waitingOffline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change is waiting for a connection} other{{count} changes are waiting for a connection}}'**
  String waitingOffline(int count);

  /// No description provided for @wasKept.
  ///
  /// In en, this message translates to:
  /// **'not removed'**
  String get wasKept;

  /// No description provided for @wasRemoved.
  ///
  /// In en, this message translates to:
  /// **'removed'**
  String get wasRemoved;

  /// No description provided for @welcomeExact.
  ///
  /// In en, this message translates to:
  /// **'Every cent adds up, and you can see why somebody owes what.'**
  String get welcomeExact;

  /// No description provided for @welcomeNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account, no daily limit, no ads.'**
  String get welcomeNoAccount;

  /// No description provided for @welcomeOffline.
  ///
  /// In en, this message translates to:
  /// **'Works without a network. Shared groups are updated later.'**
  String get welcomeOffline;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Share costs without doing the maths'**
  String get welcomeTitle;

  /// No description provided for @whatFor.
  ///
  /// In en, this message translates to:
  /// **'What for? (optional)'**
  String get whatFor;

  /// No description provided for @whoAreYou.
  ///
  /// In en, this message translates to:
  /// **'Who are you?'**
  String get whoAreYou;

  /// No description provided for @whoAreYouHint.
  ///
  /// In en, this message translates to:
  /// **'Choose your name, so the app can show what you get or still pay.'**
  String get whoAreYouHint;

  /// No description provided for @whoGot.
  ///
  /// In en, this message translates to:
  /// **'Who got the money?'**
  String get whoGot;

  /// No description provided for @whoHasAccess.
  ///
  /// In en, this message translates to:
  /// **'Who has access'**
  String get whoHasAccess;

  /// No description provided for @whoIsIn.
  ///
  /// In en, this message translates to:
  /// **'Who is in?'**
  String get whoIsIn;

  /// No description provided for @whoPaid.
  ///
  /// In en, this message translates to:
  /// **'Who paid?'**
  String get whoPaid;

  /// No description provided for @whyHint.
  ///
  /// In en, this message translates to:
  /// **'This is how the balance comes about. Tap a line for details.'**
  String get whyHint;

  /// No description provided for @withoutYou.
  ///
  /// In en, this message translates to:
  /// **'without you'**
  String get withoutYou;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @youElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Your other device'**
  String get youElsewhere;

  /// No description provided for @youGet.
  ///
  /// In en, this message translates to:
  /// **'You get {amount}'**
  String youGet(String amount);

  /// No description provided for @youObject.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get youObject;

  /// No description provided for @youOwe.
  ///
  /// In en, this message translates to:
  /// **'You still pay {amount}'**
  String youOwe(String amount);

  /// No description provided for @youPay.
  ///
  /// In en, this message translates to:
  /// **'You pay {name} {amount}'**
  String youPay(String name, String amount);

  /// No description provided for @yourIban.
  ///
  /// In en, this message translates to:
  /// **'Your IBAN'**
  String get yourIban;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @yourShare.
  ///
  /// In en, this message translates to:
  /// **'Your share {amount}'**
  String yourShare(String amount);

  /// No description provided for @yourVersion.
  ///
  /// In en, this message translates to:
  /// **'Your version: {text}'**
  String yourVersion(String text);

  /// No description provided for @youSettled.
  ///
  /// In en, this message translates to:
  /// **'You are settled'**
  String get youSettled;

  /// No description provided for @youUnsure.
  ///
  /// In en, this message translates to:
  /// **'Not everything counts yet'**
  String get youUnsure;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
