import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Categories and kinds of groups. The keys are stored and never change.
class CatalogItem {
  const CatalogItem(this.key, this.icon, this.label);

  final String key;
  final IconData icon;
  final String Function(AppLocalizations) label;
}

final List<CatalogItem> categories = [
  CatalogItem('general', Icons.receipt_long, (l) => l.catGeneral),
  CatalogItem('food', Icons.restaurant, (l) => l.catFood),
  CatalogItem('groceries', Icons.shopping_cart, (l) => l.catGroceries),
  CatalogItem('drinks', Icons.local_bar, (l) => l.catDrinks),
  CatalogItem('transport', Icons.directions_car, (l) => l.catTransport),
  CatalogItem('travel', Icons.flight, (l) => l.catTravel),
  CatalogItem('accommodation', Icons.hotel, (l) => l.catAccommodation),
  CatalogItem('entertainment', Icons.movie, (l) => l.catEntertainment),
  CatalogItem('sports', Icons.sports_soccer, (l) => l.catSports),
  CatalogItem('shopping', Icons.shopping_bag, (l) => l.catShopping),
  CatalogItem('utilities', Icons.bolt, (l) => l.catUtilities),
  CatalogItem('subscriptions', Icons.subscriptions, (l) => l.catSubscriptions),
  CatalogItem('health', Icons.medical_services, (l) => l.catHealth),
  CatalogItem('gifts', Icons.card_giftcard, (l) => l.catGifts),
];

final List<CatalogItem> groupIcons = [
  CatalogItem('trip', Icons.flight, (l) => l.kindTrip),
  CatalogItem('household', Icons.home, (l) => l.kindHousehold),
  CatalogItem('couple', Icons.favorite, (l) => l.kindCouple),
  CatalogItem('event', Icons.celebration, (l) => l.kindEvent),
  CatalogItem('other', Icons.group, (l) => l.kindOther),
];

/// Unknown keys come from newer app versions.
CatalogItem categoryOf(String key) =>
    categories.firstWhere((c) => c.key == key, orElse: () => categories.first);

CatalogItem groupIconOf(String key) =>
    groupIcons.firstWhere((c) => c.key == key, orElse: () => groupIcons.last);
