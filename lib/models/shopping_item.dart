// WHAT THIS FILE IS FOR
// Defines one line of the shopping list.

class ShoppingItem {
  const ShoppingItem({
    required this.name,
    this.quantity = '',
    this.done = false, // new items are not bought yet
  });

  // Rebuilds an item from the text saved on the device.
  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    return ShoppingItem(
      name: json['name'] as String,
      quantity: json['quantity'] as String? ?? '',
      done: json['done'] as bool? ?? false,
    );
  }

  final String name; // "coconut milk"
  final String quantity; // "1 can"; empty when the user typed the item
  final bool done; // true once it is ticked off

  // Two items with the same key are the same product ("Rice" == "rice").
  String get key => name.trim().toLowerCase();

  // Returns a copy with the tick switched on or off.
  ShoppingItem toggled() =>
      ShoppingItem(name: name, quantity: quantity, done: !done);

  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'done': done,
  };
}
