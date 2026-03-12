 /// Draft model for Add-On in EventForm
/// Used to track add-ons before saving to server
class AddOnDraft {
  int? id; // null = baru, ada id = sudah tersimpan
  String name;
  int price;
  int? promoPrice;
  DateTime? promoStartDate;
  DateTime? promoEndDate;
  bool isActive;

  AddOnDraft({
    this.id,
    required this.name,
    required this.price,
    this.promoPrice,
    this.promoStartDate,
    this.promoEndDate,
    this.isActive = true,
  });

  /// Copy with modifications
  AddOnDraft copyWith({
    int? id,
    String? name,
    int? price,
    int? promoPrice,
    DateTime? promoStartDate,
    DateTime? promoEndDate,
    bool? isActive,
  }) {
    return AddOnDraft(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      promoPrice: promoPrice ?? this.promoPrice,
      promoStartDate: promoStartDate ?? this.promoStartDate,
      promoEndDate: promoEndDate ?? this.promoEndDate,
      isActive: isActive ?? this.isActive,
    );
  }
}
